-- Orthodontic Charts - Categorised Orthodontic Charts


IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource8Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource8Id] VARCHAR(10)	 DEFAULT NULL END
GO
DELETE tPatientClinicalNoteText
	FROM dbo.PatientClinicalNoteText AS tPatientClinicalNoteText
	INNER JOIN dbo.PatientClinicalNote AS tPatientClinicalNote ON tPatientClinicalNote.[PatientClinicalNoteTextId] = tPatientClinicalNoteText.[Id]
	WHERE tPatientClinicalNote.[MigrationSource8Id] IS NOT NULL
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource8Id] IS NOT NULL
GO

SELECT d.RecordNum as PatientId,  e.Id as EpisodeId, sChartSummary.[STAFF_CODE], sChartSummary.[DATE_STAMP],
		sChartSummary.[TIME_STAMP], orthoChart.[CHART_REF], [SECTION], [Question], [Answer], [ORDER_IN_SECTION]
	INTO #DraftOrthoRecords
	FROM 
		(
		-- sections with no related questionnaire
		SELECT ocr2.[CHART_REF], occ.[SECTION], occ.[FIELD_DESCRIPTION] AS 'Question', ocr2.[FIELD_VALUE] AS 'Answer', occ.[ORDER_IN_SECTION]
			FROM dbo.DHS_ORTHO_CHART_RECORDING2 AS ocr2
			INNER JOIN dbo.DHS_ORTHO_CHART_CONFIG AS occ
				ON occ.[FIELD_NAME] = ocr2.[FIELD_NAME] AND occ.[QUESTION_CODE] IS NULL AND occ.[IS_VISIBLE] = -1 AND occ.[IS_HEADER] = 0
			LEFT JOIN dbo.DHS_ORTHO_CHART_AUTHORISATION AS oca
				ON occ.[FIELD_NAME] = oca.[FIELD_NAME] AND oca.[CHART_REF] = ocr2.[CHART_REF] AND oca.[DATE_REMOVED] IS NULL
			WHERE ocr2.[DATE_REMOVED] IS NULL
		UNION --ALL
		-- sections with questionnaire
		SELECT ocr2.[CHART_REF], occ.[SECTION], occ.[FIELD_DESCRIPTION] AS 'Question', dtd.[ANSWER_DESCRIPTION] AS 'Answer', occ.[ORDER_IN_SECTION]
			FROM dbo.DHS_ORTHO_CHART_RECORDING2 AS ocr2
			INNER JOIN dbo.DHS_ORTHO_CHART_CONFIG AS occ
				ON occ.[FIELD_NAME] = ocr2.[FIELD_NAME] AND occ.[QUESTION_CODE] IS NOT NULL AND occ.[IS_VISIBLE] = -1 AND occ.[IS_HEADER] = 0
			INNER JOIN dbo.DHS_DIAGNOSIS_TRANSFER AS dt
				ON dt.[INTERNAL_QUESTION_CODE] = occ.[QUESTION_CODE]
			INNER JOIN dbo.DHS_DIAGNOSIS_TRANSFER_DETAILS AS dtd
				ON dtd.[INTERNAL_QUESTION_CODE] = dt.[INTERNAL_QUESTION_CODE] AND ocr2.[FIELD_VALUE] = dtd.[ANSWER_CODE]
			LEFT JOIN dbo.DHS_ORTHO_CHART_AUTHORISATION AS oca
				ON occ.[FIELD_NAME] = oca.[FIELD_NAME] AND oca.[CHART_REF] = ocr2.[CHART_REF] AND oca.[DATE_REMOVED] IS NULL
			WHERE ocr2.[DATE_REMOVED] IS NULL
		) orthoChart
	INNER JOIN dbo.DHS_CHARTING_SUMMARY AS sChartSummary ON sChartSummary.[CHART_REF] = orthoChart.[CHART_REF]
	INNER JOIN dbo.DHS_EPISODE_HEADER AS sEpisodeHeader ON sEpisodeHeader.[EPISODE_NO] = sChartSummary.[EPISODE_REF]
	JOIN DEBTOR4 d on d.code = sEpisodeHeader.HOSPITAL_NO and d.Deleted = 0
	JOIN Episode e on sEpisodeHeader.EPISODE_NO = LEFT(e.EpisodeNumber,10)

-- it appears there are many instances of Ortho charts where there are only the 2 questions below. I think that if a user
-- looks at an Ortho chart in Salud Enterprise but does not enter anything the 2 records below are created.
DELETE FROM #DraftOrthoRecords WHERE [SECTION] = 'CESD' AND [Question] = 'MANDIBULE Position antéro-postérieur' AND [Answer] = '0'
DELETE FROM #DraftOrthoRecords WHERE [SECTION] = 'CESD' AND [Question] = 'Go-Gn' AND [Answer] = '0'

SELECT PatientId, EpisodeId,  CHART_REF, DATE_STAMP, TIME_STAMP, STAFF_CODE, SECTION,
	'<br><p><b>' + SECTION + '</b></p>' + cst as ClinicalSectionText
INTO #StagedOrthoRecords
	FROM 
		(SELECT PatientId, EpisodeId, /*EncounterId,*/ CHART_REF, DATE_STAMP, TIME_STAMP, STAFF_CODE, SECTION,
			(SELECT
				(SELECT 
					'<p>' + Question + ': ' + Answer + '</p>'
					FROM #DraftOrthoRecords xdor
					where xdor.PatientId = dor.PatientId and xdor.EpisodeId = dor.EpisodeId /*and xdor.EncounterId = dor.EncounterId*/ and xdor.CHART_REF = dor.CHART_REF
					and xdor.DATE_STAMP = dor.DATE_STAMP and xdor.TIME_STAMP = dor.TIME_STAMP and xdor.STAFF_CODE = dor.STAFF_CODE and xdor.SECTION = dor.SECTION
					order by coalesce(xdor.SECTION,''),coalesce(xdor.ORDER_IN_SECTION ,0)   
						FOR XML PATH, TYPE).value(N'.[1]', N'nvarchar(max)')  AS ClinicalSectionText) cst

	from #DraftOrthoRecords dor
	group by PatientId, EpisodeId, CHART_REF, DATE_STAMP, TIME_STAMP, STAFF_CODE, SECTION)QA 

Select NewId() as ClinicalTextId, PatientId, sor2.EpisodeId, encounter.EncounterId , CHART_REF, DATE_STAMP, TIME_STAMP, STAFF_CODE, N'<p><b>Catégorisé tableau orthodontique</b></p>' as TitleText,
(	select	(
		select ClinicalSectionText
				from #StagedOrthoRecords sor
				where sor.PatientId = sor2.PatientId and sor.EpisodeId = sor2.EpisodeId and sor.CHART_REF = sor2.CHART_REF
					and sor.DATE_STAMP = sor2.DATE_STAMP and sor.TIME_STAMP = sor2.TIME_STAMP and sor.STAFF_CODE = sor2.STAFF_CODE
				order by SECTION
				FOR XML PATH, TYPE).value(N'.[1]', N'nvarchar(max)') As ClinicalText ) ct
	into #FinalOrthoRecords 
	from #StagedOrthoRecords sor2
	OUTER APPLY (SELECT TOP 1 [Id] AS EncounterId
		FROM dbo.Encounter AS tEncounter
		WHERE tEncounter.[EpisodeId] = sor2.EpisodeId AND tEncounter.[ProviderId] = sor2.[STAFF_CODE] 
			AND CAST(tEncounter.[EncounterDate] AS DATE) = CAST(sor2.[DATE_STAMP] AS DATE)) encounter
	GROUP BY PatientId, sor2.EpisodeId, encounter.EncounterId, CHART_REF, DATE_STAMP, TIME_STAMP, STAFF_CODE

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

INSERT INTO dbo.PatientClinicalNote ([PatientId], [EpisodeId], [EncounterId], [Status], [PatientClinicalNoteTextId],
			[DateEntered], [ProviderId], [ClinicId], [Attached], [AuthStatus], [MigrationSource8Id])

	SELECT fo.PatientId, fo.EpisodeId, fo.EncounterId, 1 /* ePatientClinicalNoteStatus.Confirmed */, fo.ClinicalTextId, 
	Tzdb.ConvertZone(DATEADD(MILLISECOND, DATEDIFF(MILLISECOND, '1899-12-30', TIME_STAMP), DATE_STAMP), @timezone, @timezone, 1, 1),
	STAFF_CODE, 'UDH', 0 /* eAttached.Patient */, 0 /* eAuthorisationStatus.NotRequired */, CHART_REF
	FROM #FinalOrthoRecords fo

		INSERT INTO dbo.PatientClinicalNoteText ([Id], [ClinicalNoteText])
		SELECT 
		fo.ClinicalTextId, fo.TitleText + fo.ct
		FROM #FinalOrthoRecords fo

DROP TABLE #DraftOrthoRecords
DROP TABLE #StagedOrthoRecords
DROP TABLE #FinalOrthoRecords
GO
