-- BPE

/*

                  dbo.CustomerFormWidgetImage           dbo.CustomerFormWidget                dbo.CustomerFormResponse
                             [Id]              [TemplateImageId] [CustomerFormId] [Id]         [CustomerFormWidgetId]
                              ^                        ^                 |         ^                     ^
                              |                        |                 |         |                     |
                              --------------------------                 |         -----------------------
                                                                         |
                                                                         v
       dbo.ChartPatienteForm                               dbo.CustomerForm            dbo.CustomerFormDataDirectory            eForm.CPPPSRv2
  [eFormDataId] [eFormInstanceId] [eFormReferenceId]      [ReferenceId] [Id]       [customerFormId] [customerFormDataId]             [Id]
        ^               ^                 ^                     ^        ^^               ^                  ^                        ^^
        |               |                 |                     |        ||               |                  |                        ||
        |               |                 -----------------------        |-----------------                  --------------------------|
        |               |                                                |                                                             |
        |               --------------------------------------------------                                                             |
        |                                                                                                                              |
        --------------------------------------------------------------------------------------------------------------------------------

*/

IF (SELECT COUNT(1) FROM dbo.DHS_PERIO_PSR) > 0
BEGIN
	IF COL_LENGTH('eForm.CPPPSRv2', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE eForm.CPPPSRv2 ADD [MigrationSourceId] INT DEFAULT NULL END
	DELETE FROM eForm.CPPPSRv2
END

IF COL_LENGTH('dbo.CustomerFormDataDirectory', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CustomerFormDataDirectory ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.CustomerFormDataDirectory WHERE [MigrationSourceId] IS NOT NULL AND [Context] = 'CPPPSRv2'
GO

IF COL_LENGTH('dbo.CustomerFormEvent', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CustomerFormEvent ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.CustomerFormEvent WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ChartPatienteForm', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ChartPatienteForm ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.ChartPatienteForm WHERE [MigrationSourceId] IS NOT NULL
GO


IF (SELECT COUNT(1) FROM dbo.DHS_PERIO_PSR) > 0
BEGIN
	DECLARE @bpeCustomerFormId AS UNIQUEIDENTIFIER = (SELECT TOP 1 [Id] FROM dbo.CustomerForm WHERE [Reference] = 'CPPPSRv2' AND [Deleted] = 0 ORDER BY [Version] DESC)

	-- the clinical migration workflow is created as part of the encounter migration
	DECLARE @workflowId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Workflow WHERE [Name] = 'Migration' AND [Deleted] = 0)
	DECLARE @workflowPageId AS UNIQUEIDENTIFIER = (SELECT TOP 1 [Id] FROM dbo.WorkflowPage WHERE [WorkflowId] = @workflowId AND [Deleted] = 0)
	DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

	SELECT NEWID() AS eFormId, tEpisode.[Id] AS EpisodeId, sPerio.[SEXTANTS1], sPerio.[SEXTANTS2], sPerio.[SEXTANTS3],
			sPerio.[SEXTANTS4], sPerio.[SEXTANTS5], sPerio.[SEXTANTS6], sPerio.[COMMENTS],
			Tzdb.ConvertZone(RECORDED_ON, @timezone, @timezone, 1, 1) as CreatedDate, tPatient.[RecordNum] AS PatientId,
			tUser.[name] AS UserId, sPerio.[PERIO_PSR_ID]
		INTO #BPERecords
		FROM dbo.DHS_PERIO_PSR AS sPerio
		INNER JOIN dbo.Episode AS tEpisode ON sPerio.[EPISODE_NO] = LEFT(tEpisode.[EpisodeNumber], 10) COLLATE DATABASE_DEFAULT
		INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[Recordnum] = tEpisode.[PatientId]
		LEFT JOIN dbo.WINLOGON AS tUser ON tUser.[name] COLLATE DATABASE_DEFAULT = sPerio.[RECORDED_BY]
		WHERE [SEXTANTS1] <> '' OR [SEXTANTS2] <> '' OR [SEXTANTS3] <> '' OR [SEXTANTS4] <> '' OR [SEXTANTS5] <> ''
			OR [SEXTANTS6] <> '' OR [COMMENTS] <> ''

	INSERT INTO eForm.CPPPSRv2 ([Id], [CreatedDate], [Sextant1], [Sextant2], [Sextant3], [Sextant4], [Sextant5], [Sextant6],
			[TextArea7], [MigrationSourceId])
		SELECT [eFormId], [CreatedDate], [SEXTANTS1], [SEXTANTS2], [SEXTANTS3], [SEXTANTS4], [SEXTANTS5], [SEXTANTS6],
			[COMMENTS], [PERIO_PSR_ID]
		FROM #BPERecords

	INSERT INTO dbo.CustomerFormDataDirectory ([CreatedDate], [CustomerFormId], [CustomerFormDataId], [PatientId],
			[Context], [UserId], [LocationId], [Status], [Completable], [MigrationSourceId])
		SELECT 
			[CreatedDate], @bpeCustomerFormId, [eFormId], [PatientId], 'CPPPSRv2', COALESCE([Userid], 'MIGRATION'),
			'UDH', 3 /* CustomerFormDataStatus.Complete */, 1, [PERIO_PSR_ID]
		FROM #BPERecords

	INSERT INTO dbo.ChartPatienteForm ([CreatedDate], [EpisodeId], [PatientId], [WorkflowPageId],
			[eFormInstanceId], [eFormReferenceId], [eFormDataId], [Status], [AuthStatus], [MigrationSourceId])
		SELECT br.[CreatedDate], br.[EpisodeId], br.[PatientId], @workflowPageId, cfd.[CustomerFormId], cf.[ReferenceId],
			br.[eFormId], 0 /* eCustomerFormSaveStatus.AddedAndComplete */, 0 /* eAuthorisationStatus.NotRequired */,
			[PERIO_PSR_ID]
		FROM #BPERecords br
		INNER JOIN CustomerFormDataDirectory AS cfd ON cfd.[CustomerFormDataId] = br.[eFormId]
		INNER JOIN CustomerForm AS cf ON cf.[Id] = cfd.[CustomerFormId]

	INSERT INTO dbo.CustomerFormEvent ([EventBy], [EventType], [CustomerFormDataId], [EventDate], [MigrationSourceId])
		SELECT COALESCE([UserId], 'MIGRATION'), 4 /* CustomerFormsEventType.Complete */, [eFormId], [CreatedDate],
			[PERIO_PSR_ID]
		FROM #BPERecords

	DROP TABLE IF EXISTS #BPERecords
END
