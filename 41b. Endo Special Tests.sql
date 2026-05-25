--Titanium Authorised Sql140
-- Endo Special Tests

IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource6Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource6Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE tPatientClinicalNoteText
	FROM dbo.PatientClinicalNoteText AS tPatientClinicalNoteText
	INNER JOIN dbo.PatientClinicalNote AS tPatientClinicalNote ON tPatientClinicalNote.[PatientClinicalNoteTextId] = tPatientClinicalNoteText.[Id]
	WHERE tPatientClinicalNote.[MigrationSource6Id] IS NOT NULL
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource6Id] IS NOT NULL
GO

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

DECLARE @shortDateTimePattern AS NVARCHAR(100) = (SELECT TOP 1 [ConfigValue] 
	FROM dbo.Configuration AS tConfiguration
	INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
	WHERE [ConfigurationKey] = 'Configuration.System.Localisation.Default Short Date Time Pattern'
		AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

;with AllCharts
as
(
	select chart_ref, EPISODE_REF, MOUTH_AREA, DATE_INSERTED, INSERTED_BY, AUTHORISED,AUTHORISED_BY, AUTHORISED_DATE
	from DHS_CHART_ENDO_GRID
	where DATE_REMOVED is null
	group by chart_ref, EPISODE_REF, MOUTH_AREA, DATE_INSERTED, INSERTED_BY, AUTHORISED,AUTHORISED_BY, AUTHORISED_DATE
),
OrderedCharts  -- find the record with the most recent insertion date to find latest authorisation info. 
as
(
	select 
	ROW_NUMBER() over (partition by chart_ref, episode_ref order by /*authorised,*/ date_inserted desc, authorised_date desc) as Relevance,
	CHART_REF as ChartRef,
	EPISODE_REF as EpisodeRef,
	MOUTH_AREA as ToothNumber,
	DATE_INSERTED as DateInserted, 
	INSERTED_BY as InsertedBy, 
	AUTHORISED as Authorised, 
	AUTHORISED_BY as AuthorisedBy, 
	AUTHORISED_DATE as AuthorisedDate
from AllCharts
)
select *
into #AuthorisationInfo
from OrderedCharts
where Relevance = 1

SELECT
		[CHART_REF] COLLATE DATABASE_DEFAULT AS 'ChartRef',
		[EPISODE_REF] COLLATE DATABASE_DEFAULT AS 'EpisodeRef',
		[SPEC_TESTS_GRID_MOUTH_AREA] COLLATE DATABASE_DEFAULT AS 'SpecialTestsTn',
		[DATE_INSERTED],
		CAST([SPEC_TESTS_EPT] AS VARCHAR(10)) AS 'SPEC_TESTS_EPT',
		[SPEC_TESTS_COLD] COLLATE DATABASE_DEFAULT AS 'SPEC_TESTS_COLD',
		[SPEC_TESTS_HEAT] COLLATE DATABASE_DEFAULT AS 'SPEC_TESTS_HEAT',
		[SPEC_TESTS_PALPATION] COLLATE DATABASE_DEFAULT AS 'SPEC_TESTS_PALPATION',
		[SPEC_TESTS_PERCUSSION] COLLATE DATABASE_DEFAULT AS 'SPEC_TESTS_PERCUSSION',
		[SPEC_TESTS_MOBILITY] COLLATE DATABASE_DEFAULT AS 'SPEC_TESTS_MOBILITY',
		[SPEC_TESTS_PERIO] COLLATE DATABASE_DEFAULT AS 'SPEC_TESTS_PERIO',
		CAST([SPEC_TESTS_BITING_CHEW] AS VARCHAR(10)) AS 'SPEC_TESTS_BITING_CHEW',
		[INSERTED_BY]
	INTO #BaseSummary 
	FROM dbo.DHS_CHART_ENDO_GRID
	WHERE [DATE_REMOVED] IS NULL

	SELECT [ChartRef], [EpisodeRef], [SpecialTestsTn], [DATE_INSERTED], [INSERTED_BY], sEndoConfig.[DESCRIPTION],sEndoConfig.[ORDER_IN_SECTION],
		COALESCE(sEndoCombo.[DESCRIPTION] COLLATE DATABASE_DEFAULT,  [TestResults]) AS 'Result'
	INTO #Staging1
	FROM #BaseSummary
	UNPIVOT ([TestResults] FOR [TestText] IN ([SPEC_TESTS_EPT], [SPEC_TESTS_BITING_CHEW], [SPEC_TESTS_COLD], [SPEC_TESTS_HEAT],
		[SPEC_TESTS_PALPATION], [SPEC_TESTS_PERCUSSION], [SPEC_TESTS_MOBILITY], [SPEC_TESTS_PERIO])
		) testResults
	INNER JOIN dbo.DHS_CHART_ENDO_CONFIG AS sEndoConfig ON sEndoConfig.[FIELD_CODE] COLLATE DATABASE_DEFAULT = [TestText]
	LEFT JOIN dbo.DHS_CHART_ENDO_CMB AS sEndoCombo ON sEndoCombo.[CODE] COLLATE DATABASE_DEFAULT = [TestResults] 
		AND sEndoCombo.[FIELD_CODE] COLLATE DATABASE_DEFAULT = sEndoConfig.[FIELD_CODE]

 select ChartRef, EpisodeRef,DATE_INSERTED, INSERTED_BY, SpecialTestsTn,
	(SELECT '<p><b><br> Tooth Number ' + SpecialTestsTn + '</b></p>' +
	STRING_AGG('<p>' + DESCRIPTION + ': ' + Result + '</p>','') WITHIN GROUP (ORDER BY ORDER_IN_SECTION ASC))ct
into #Staging2
from #Staging1 s21
group by ChartRef, EpisodeRef,DATE_INSERTED, INSERTED_BY, SpecialTestsTn


select st22.ChartRef, st22.EpisodeRef, AUTHORISED, DATE_INSERTED, INSERTED_BY,
	'<p><b>Endo Special Tests </b></p><br><p> Inserted by ' + INSERTED_BY + ' on ' + Format(DATE_INSERTED,@shortDateTimePattern) as Title,
	case when AUTHORISED = -1 then '<p>Authorised by ' + COALESCE(ai.AuthorisedBy,'') + ' on ' + Format(ai.AuthorisedDate,@shortDateTimePattern) + '</p>' 
			else '' end AS Authorisation,
		(select (STRING_AGG(ct,'') WITHIN GROUP (ORDER BY SpecialTestsTn ASC) )
	from #Staging2 st21 
		where st21.ChartRef = st22.ChartRef and st21.EpisodeRef = st22.EpisodeRef and st21.INSERTED_BY = st22.INSERTED_BY and st21.DATE_INSERTED = st22.DATE_INSERTED) ctt
into #FinalSpecTests
from #Staging2 st22
JOIN #AuthorisationInfo ai on ai.ChartRef = st22.ChartRef and ai.EpisodeRef = st22.EpisodeRef and ai.InsertedBy = st22.INSERTED_BY and ai.DateInserted = st22.DATE_INSERTED
group by st22.ChartRef, st22.EpisodeRef, DATE_INSERTED, INSERTED_BY, AUTHORISED, ai.AuthorisedBy, ai.AuthorisedDate
select * from #FinalSpecTests

insert into PatientClinicalNote (PatientId, EpisodeId, EncounterId, Status, PatientClinicalNoteTextId, DateEntered,
			ProviderId, ClinicId, Attached, AuthStatus, MigrationSource6Id)
	select	e.PatientId, e.Id, x.Id,  1 /* ePatientClinicalNoteStatus.Confirmed */, NEWID(),
			Tzdb.ConvertZone(fst.Date_Inserted, @timezone, @timezone, 1, 1), fst.Inserted_By, 'UDH',
			0 /* eAttached.Patient */, 0 /* eAuthorisationStatus.NotRequired */, ChartRef
	from #FinalSpecTests fst
	join Episode e on fst.EpisodeRef = LEFT(e.episodenumber,10)
	outer apply
		(select top 1 Id from Encounter en where en.EpisodeId = e.Id and en.ProviderId = fst.Inserted_By and 
		CAST(en.EncounterDate as date) = cast(fst.Date_Inserted as date)) x

insert into PatientClinicalNoteText (Id, ClinicalNoteText)
	select pcn.PatientClinicalNoteTextId, fst.Title + fst.Authorisation + fst.ctt
	from PatientClinicalNote pcn
	join #FinalSpecTests fst on pcn.MigrationSource6Id = fst.ChartRef
	where pcn.MigrationSource6Id is not null

drop table #AuthorisationInfo
drop table #BaseSummary
drop table #Staging1
drop table #Staging2
drop table #FinalSpecTests

GO
