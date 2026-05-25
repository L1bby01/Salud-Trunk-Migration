--Titanium Authorised Sql140
--Endo Recording
-- MigrationSource5Id consists of ChartRef plus _1 or _2 to cater for ChartRefs that contain more than 1 Tooth Number
IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource5Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource5Id] VARCHAR(12) DEFAULT NULL END
GO
DELETE tPatientClinicalNoteText
	FROM dbo.PatientClinicalNoteText AS tPatientClinicalNoteText
	INNER JOIN dbo.PatientClinicalNote AS tPatientClinicalNote ON tPatientClinicalNote.[PatientClinicalNoteTextId] = tPatientClinicalNoteText.[Id]
	WHERE tPatientClinicalNote.[MigrationSource5Id] IS NOT NULL
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource5Id] IS NOT NULL
GO
DECLARE @shortDateTimePattern AS NVARCHAR(100) = (SELECT TOP 1 [ConfigValue] 
	FROM dbo.Configuration AS tConfiguration
	INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
	WHERE [ConfigurationKey] = 'Configuration.System.Localisation.Default Short Date Time Pattern'
		AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

;with AllCharts
as
(
	select chart_ref, EPISODE_REF, MOUTH_AREA, DATE_INSERTED, INSERTED_BY, AUTHORISED,AUTHORISED_BY, AUTHORISED_DATE
	from DHS_CHART_ENDO_RECORDING
	where DATE_REMOVED is null
	group by chart_ref, EPISODE_REF, MOUTH_AREA, DATE_INSERTED, INSERTED_BY, AUTHORISED,AUTHORISED_BY, AUTHORISED_DATE
),
OrderedCharts  -- find the record with the most recent insertion date to find latest authorisation info. 
-- Note: one chart ref has 2 tooth numbers - it will be split into 2 notes.('0000071962')
as
(
	select 
	ROW_NUMBER() over (partition by chart_ref, episode_ref, mouth_area order by /*authorised,*/ date_inserted desc, authorised_date desc) as Relevance,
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

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
	SELECT
		[CHART_REF] COLLATE DATABASE_DEFAULT AS 'ChartRef',
		[EPISODE_REF] COLLATE DATABASE_DEFAULT AS 'EpisodeRef',
		[MOUTH_AREA] COLLATE DATABASE_DEFAULT AS 'ToothNumber',
		COALESCE(sEndoSection.DESCRIPTION,'') COLLATE DATABASE_DEFAULT AS [Section],
		COALESCE(sEndoSection.TAB_NUMBER,-1) as TAB_NUMBER,
		COALESCE(sEndoSection.DISPLAY_ORDER,-1) AS DISPLAY_ORDER,
		COALESCE(sEndoConfig.[ORDER_IN_SECTION],-1) as ORDER_IN_SECTION,
		COALESCE(sEndoConfig.[DISPLAY_DESCRIPTION] COLLATE DATABASE_DEFAULT,'') AS 'FieldDescription',
		CASE
			WHEN sEndoConfig.[TYPE] IN ('YN','YND') THEN
				CASE
					WHEN [Value] = -1 THEN 'Y'
					WHEN [Value] IS NULL THEN 'D'
					ELSE 'N'
				END 
			WHEN sEndoConfig.[Type] = 'SC' THEN sEndoCombo.[DESCRIPTION] COLLATE DATABASE_DEFAULT 
			ELSE COALESCE([VALUE],'') COLLATE DATABASE_DEFAULT
		END AS 'FieldValue',
		COALESCE([FREE_TEXT_VALUE] COLLATE DATABASE_DEFAULT, '') AS 'DescriptiveNotes'
	INTO #BaseEndoRecording
	FROM dbo.DHS_CHART_ENDO_RECORDING AS sEndoRecording
	LEFT JOIN dbo.DHS_CHART_ENDO_CONFIG AS sEndoConfig ON sEndoRecording.[FIELD_NAME] = sEndoConfig.[FIELD_CODE]

	LEFT JOIN dbo.DHS_CHART_ENDO_SECTION AS sEndoSection ON sEndoConfig.[SECTION] = sEndoSection.[CODE]
	LEFT JOIN dbo.DHS_CHART_ENDO_CMB AS sEndoCombo ON sEndoRecording.[VALUE] = sEndoCombo.[CODE] AND sEndoConfig.[FIELD_CODE] = sEndoCombo.[FIELD_CODE] 
	WHERE [DATE_REMOVED] IS NULL
	GROUP BY [Episode_Ref], [Chart_Ref], MOUTH_AREA, sEndoConfig.DISPLAY_DESCRIPTION,
		sEndoSection.[DESCRIPTION], sEndoSection.TAB_NUMBER, sEndoSection.DISPLAY_ORDER, sEndoConfig.[ORDER_IN_SECTION], sEndoConfig.TYPE, FREE_TEXT_VALUE, sEndoCombo.DESCRIPTION,sEndoRecording.VALUE

/* String_agg version	*/	
select ChartRef, EpisodeRef, ToothNumber, Section,TAB_NUMBER, DISPLAY_ORDER,
	string_agg('<p>' + FieldDescription + ': ' + FieldValue +  '</p><p><i>' + COALESCE(DescriptiveNotes,'') + '</i></p>','')  WITHIN GROUP (ORDER BY ORDER_IN_SECTION ASC) ct
	into #StagedEndoRecording
		FROM #BaseEndoRecording 
	GROUP BY ChartRef, EpisodeRef, ToothNumber,Section, TAB_NUMBER, DISPLAY_ORDER

select ser.ChartRef, ser.EpisodeRef,  ai.InsertedBy, ai.DateInserted, ai.Authorised, ai.AuthorisedBy, ai.AuthorisedDate,
row_number() over (partition by ser.chartref order by ser.toothNumber) as DupChartRef,
'<p><b>Endo Recording for tooth ' + ser.ToothNumber + '</b></p><br>'
	 + '<p>Inserted by ' + InsertedBy + ' on ' + Format(DateInserted,@shortDateTimePattern) + '</p>' as Title,
case when Authorised = -1 then '<p>Authorised by ' + COALESCE(AuthorisedBy,'') + ' on ' + Format(AuthorisedDate,@shortDateTimePattern) + '</p>' else '' end AS Authorisation,
string_agg ('<br><p><b>' + Section + '</b></p>' +  CAST(ct as nvarchar(max)),'') WITHIN GROUP (ORDER BY 
					TAB_NUMBER, DISPLAY_ORDER, Section)   ctt
into #FinalEndoRecording
from #StagedEndoRecording ser
JOIN #AuthorisationInfo ai on ser.ChartRef = ai.ChartRef and ser.ToothNumber = ai.ToothNumber and ser.EpisodeRef = ai.EpisodeRef
group by ser.ChartRef, ser.EpisodeRef, ser.ToothNumber, InsertedBy, DateInserted, Authorised, AuthorisedBy, AuthorisedDate

insert into PatientClinicalNote (PatientId, EpisodeId, EncounterId, Status, PatientClinicalNoteTextId, DateEntered,
	ProviderId, ClinicId, Attached, AuthStatus, MigrationSource5Id)

	select e.PatientId, e.Id, x.Id, 1 /* ePatientClinicalNoteStatus.Confirmed */, NEWID(),
	Tzdb.ConvertZone(fer.DateInserted, @timezone, @timezone, 1, 1), fer.InsertedBy, 'UDH',
	0 /* eAttached.Patient */, 0 /* eAuthorisationStatus.NotRequired */, 
	fer.ChartRef + '_' +  cast(fer.DupChartRef as varchar(1))
	from #FinalEndoRecording fer
	join Episode e on fer.EpisodeRef = LEFT(EpisodeNumber,10)
	outer apply
	(select top 1 Id from Encounter en where en.EpisodeId = e.Id and en.ProviderId = fer.InsertedBy and CAST(en.EncounterDate as date) = cast(fer.DateInserted as date)) x

insert into PatientClinicalNoteText (Id, ClinicalNoteText)
select pcn.PatientClinicalNoteTextId, fer.Title + fer.Authorisation + fer.ctt
	from PatientClinicalNote pcn 
	join #FinalEndoRecording fer on fer.ChartRef = left(pcn.MigrationSource5Id,10) and fer.DupChartRef = RIGHT(pcn.MigrationSource5Id,1)
where pcn.MigrationSource5Id is not null

drop table #BaseEndoRecording
drop table #StagedEndoRecording
drop table #FinalEndoRecording
drop table #AuthorisationInfo

GO
