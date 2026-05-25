--Titanium Authorised Sql140
-- Vitality Tests

IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource9Id') IS NULL 
BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource9Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE tPatientClinicalNoteText
	FROM dbo.PatientClinicalNoteText AS tPatientClinicalNoteText
	INNER JOIN dbo.PatientClinicalNote AS tPatientClinicalNote ON tPatientClinicalNote.[PatientClinicalNoteTextId] = tPatientClinicalNoteText.[Id]
	WHERE tPatientClinicalNote.[MigrationSource9Id] IS NOT NULL
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource9Id] IS NOT NULL
GO

DECLARE @DefaultLanguage NVARCHAR(64) = (SELECT l.[Description]
										FROM dbo.ConfigurationData cd 
										join dbo.[Configuration] c ON c.Id = cd.ConfigId and c.ConfigurationKey = 'Configuration.System.Localisation.Default Language'
										join dbo.[Language] l ON l.Id = cd.ConfigValue)


DECLARE @shortDateTimePattern AS NVARCHAR(100) = (SELECT TOP 1 [ConfigValue] 
	FROM dbo.[Configuration] AS tConfiguration
	INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
	WHERE [ConfigurationKey] = 'Configuration.System.Localisation.Default Short Date Time Pattern'
		AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @American bit = (select CASe when LEFT(@timezone,7) = 'America' then 1 else 0 end)

DECLARE @VitalityTestCases TABLE (ColumnName VARCHAR(64),EnglishDescription VARCHAR(64), FrenchDescription VARCHAR(64))

INSERT INTO @VitalityTestCases VALUES
	('EPT','EPT','Vitalométrie'),
	('COLD','Cold','Froid'),
	('HEAT','Heat','Chaud'),
	('PALPATION','Palpation','Palpation'),
	('PERCUSSION_TENDERNESS','Percussion Tenderness','Percussion - sensibilité'),
	('PERCUSSION_SOUND','Percussion Sound','Son de percussion'),
	('MOBILITY','Mobility','Mobilité'),
	('PERIO','Perio','Parodonte'),
	('BITING','Biting - malocclusion','Surocclusion'),
	('CHANGE_OF_POSITION','Change of Position','Changement position'),
	('COLOUR_CHANGES','Colour Changes','Changement couleur'),
	('SENSIBILITY','Sensibility','Sensibilité')

DECLARE @OtherTerminology TABLE (American bit, DefaultLanguage NVARCHAR(64), Insertion VARCHAR(64), Authorisation VARCHAR(64), 
Title VARCHAR(64), Tooth VARCHAR(6))
INSERT INTO @OtherTerminology  VALUES
(0, 'English', 'Inserted by ', 'Authorised by ', 'Vitality Tests', 'Tooth '),
(1, 'English', 'Inserted by ', 'Authorized by ', 'Vitality Tests', 'Tooth '),
(1, 'Francais', 'Inséré par ', 'Autorisé par ', 'Tests de vitalité','Dent ')

DECLARE @Title VARCHAR(64) = (select Title from @OtherTerminology where DefaultLanguage = @DefaultLanguage)
DECLARE @Insertion VARCHAR(64) = (select Insertion from @OtherTerminology where DefaultLanguage = @DefaultLanguage)
DECLARE @Authorisation VARCHAR(64) = (select Authorisation from @OtherTerminology where DefaultLanguage = @DefaultLanguage)
DECLARE @Tooth varchar(6) = (select Tooth from @OtherTerminology where DefaultLanguage = @DefaultLanguage)

; WITH VitalityTests
AS
(
	SELECT 
		e.Id AS EpisodeId, d.RecordNum AS PatientId, st.CHART_REF, MAX(st.NOTES) AS Notes, cs.STAFF_CODE AS InsertedBy, 
		MAX(DATE_INSERTED) AS DateInserted, 
		MAX(st.AUTHORISED_BY) AS AuthorisedBy,MAX(AUTHORISED_DATE) AS DateAuthorised
	FROM DHS_SPECIAL_TESTS st
	JOIN DHS_CHARTING_SUMMARY cs ON st.CHART_REF = cs.CHART_REF
	JOIN Episode e on EPISODE_NO = LEFT(e.EpisodeNumber,10)
	JOIN DEBTOR4 d on e.PatientId = d.RecordNum AND d.Deleted = 0
	WHERE DATE_REMOVED IS NULL
	GROUP BY e.Id, st.CHART_REF, d.RecordNum, cs.STAFF_CODE
), 
TestDetails 
AS 
(
	SELECT  
	PatientId, EpisodeId, InsertedBy, DateInserted, AuthorisedBy, DateAuthorised, Notes, CHART_REF, TOOTH_NO,  
	CASE WHEN @DefaultLanguage = 'Francais' THEN vtc.FrenchDescription ELSE vtc.EnglishDescription END AS TestDescription, 
	COALESCE( stc.[Description],TestValue,'') AS DecodedTestValue--
	FROM
		(
		SELECT  
			PatientId, EpisodeId, InsertedBy, DateInserted, AuthorisedBy, DateAuthorised, Notes, stv.CHART_REF, stv.TOOTH_NO, 
			EPT, COLD, HEAT, PALPATION, PERCUSSION_TENDERNESS, PERCUSSION_SOUND, MOBILITY,PERIO, 
			CAST(BITING AS VARCHAR(20)) AS BITINGCHAR,CHANGE_OF_POSITION,COLOUR_CHANGES,SENSIBILITY
		FROM DHS_SPECIAL_TESTS_VITALITY stv
		JOIN VitalityTests vt ON stv.CHART_REF = vt.CHART_REF  
		WHERE stv.DATE_REMOVED IS NULL ) p
		UNPIVOT
		(
			TestValue FOR TestName IN 
					(EPT,COLD,HEAT,PALPATION,PERCUSSION_TENDERNESS,PERCUSSION_SOUND,MOBILITY,PERIO,BITINGCHAR,CHANGE_OF_POSITION,
					COLOUR_CHANGES,SENSIBILITY) 
		) upvt
	LEFT JOIN DHS_SPECIAL_TESTS_CONFIG stc ON stc.CODE = upvt.TestValue
	JOIN @VitalityTestCases vtc ON REPLACE(vtc.ColumnName,'BITING','BITINGCHAR') = TestName

)
SELECT
	PatientId, EpisodeId, InsertedBy, DateInserted, Chart_REF AS MigrationSource9Id,
	Title + COALESCE(Authorisation,'') + ClinicalText + NotesText AS FullClinicalText
INTO #StagedVitalityTests
FROM 
(
	SELECT PatientId, EpisodeId, InsertedBy, DateInserted, CHART_REF, 
	'<p><b>' + @Title + '</p></b>'+ '<p>' + @Insertion
		+ InsertedBy + ' on ' + Format(DateInserted,@shortDateTimePattern) + '</p>'  AS Title,
	'<p>' + @Authorisation + AuthorisedBy + ' on ' + Format(DateAuthorised,@shortDateTimePattern) + '</p>' AS Authorisation,
	CASE WHEN len(Notes) > 0 THEN '<br><p> Annotation: ' + Notes + '</p>' ELSE '' END AS NotesText,
	STRING_AGG(ToothHeading + TestResults,'')  AS ClinicalText
	FROM
		(
		SELECT PatientId, EpisodeId, InsertedBy, DateInserted, AuthorisedBy, DateAuthorised, Notes, CHART_REF, 
		'<p><b><br>'+ @Tooth + TOOTH_NO + '</p></b>' AS ToothHeading,
		STRING_AGG('<p>' + TestDescription + ': ' + DecodedTestValue + '</p>','') AS TestResults,
		CASE WHEN len(Notes) > 0 THEN '<p>Annotation: ' + Notes + '</p>' ELSE '' END AS NotesText


		FROM TestDetails vt 
		GROUP BY PatientId, EpisodeId, InsertedBy, DateInserted, AuthorisedBy, DateAuthorised, Notes, CHART_REF,TOOTH_NO
		) z
	GROUP BY PatientId, EpisodeId, InsertedBy, DateInserted, AuthorisedBy, DateAuthorised, Notes, CHART_REF )x

INSERT INTO PatientClinicalNote (PatientId, EpisodeId, EncounterId, [Status], PatientClinicalNoteTextId, DateEntered,
			ProviderId, ClinicId, Attached, AuthStatus, MigrationSource9Id)
	SELECT	svt.PatientId, svt.EpisodeId, x.Id,  1 /* ePatientClinicalNoteStatus.Confirmed */, NEWID(),
			Tzdb.ConvertZone(svt.DateInserted, @timezone, @timezone, 1, 1), InsertedBy, 'UDH',
			0 /* eAttached.Patient */, 0 /* eAuthorisationStatus.NotRequired */, MigrationSource9Id
	FROM #StagedVitalityTests svt
	OUTER APPLY
		(SELECT TOP 1 Id FROM Encounter en WHERE en.EpisodeId = EpisodeId AND en.ProviderId = svt.InsertedBy AND 
		CAST(en.EncounterDate AS DATE) = CAST(svt.DateInserted AS DATE)) x

INSERT INTO PatientClinicalNoteText (Id, ClinicalNoteText)
	SELECT pcn.PatientClinicalNoteTextId, svt.FullClinicalText
	FROM PatientClinicalNote pcn
	JOIN #StagedVitalityTests svt ON pcn.MigrationSource9Id = svt.MigrationSource9Id
	WHERE pcn.MigrationSource9Id IS NOT NULL

DROP TABLE #StagedVitalityTests