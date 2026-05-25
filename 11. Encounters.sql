-- Encounters


IF COL_LENGTH('dbo.Encounter', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.Encounter ADD [MigrationSource1Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.Encounter WHERE [MigrationSource1Id] IS NOT NULL
GO

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID()


-- create an (inactive) 'migration' workflow if it doesn't exist
DECLARE @workflowId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Workflow WHERE [Name] = 'Migration' AND [Deleted] = 0)
IF @workflowId IS NULL
BEGIN
	SET @workflowId = NEWID()
	INSERT INTO dbo.WorkflowPage ([WorkflowId], [Name], [Position], [Type], [Page], [DisplayType])
		VALUES (@workflowId, 'Treatment', 1, 1, 4, 1)
	INSERT INTO dbo.Workflow ([Id], [Name], [ActiveStatus])
		VALUES (@workflowId, 'Migration', 2 /* inactive */)
END


-- create an (inactive) 'migration' encounter type if it doesn't exist
DECLARE @encounterTypeId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.EncounterType WHERE [Description] = 'Migration')
IF @encounterTypeId IS NULL
BEGIN
	SET @encounterTypeId = NEWID()
	INSERT INTO dbo.EncounterType ([Id], [ActiveStatus], [Description], [Appointment], [InternalExternal],
			[PatientVisitType], [CompletedTreatmentDateRule], [DefaultAppointmentValue])
		VALUES (@encounterTypeId, 2 /* inactive */, 'Migration', 1 /* appointment optional */, 0 /* internal */,
			0 /* in person */, 2 /* do nothing */, 0)

	-- the clinical migration encounter type uses the previously created migration workflow
	INSERT INTO dbo.EncounterTypeWorkflow ([EncounterTypeId], [WorkflowId])
		VALUES (@encounterTypeId, @workflowId)
END


-- encounters (for appointments), but no duplicate encounters should be added as this impacts subsequent migrations
INSERT INTO dbo.Encounter ([EncounterDate], [EncounterNumber], [Status], [AuthStatus],
		[EpisodeId], [EncounterTypeId], [ProviderId], [ClinicId], [AppointmentId], [WorkflowId], [UserId],
		[MigrationSource1Id])
	SELECT tAppointment.[Date],  1 /* will be re-numbered in a later migration */,
		1 /* eEncounterStatus.Closed */, 0 /* eAuthorisationStatus.NotRequired */, x.[EpisodeId], @encounterTypeId,
		tAppointment.[Dentist], x.[ClinicId], tAppointment.[uidApptID], @workflowId,
		'MIGRATION', tAppointment.[MigrationSourceId]
	FROM -- group appointments by patient, date, episode, dentist, clinic to avoid duplicate encounters
		(SELECT  [Date], [dentist], ISNULL([clinicCode], 'UDH') AS ClinicId, [ridPatient], [episodeId],
				MAX(a.[MigrationSourceId]) AS MigrationSourceId
			FROM APPT6 AS a
			INNER JOIN dbo.EpisodeLink tEpisodeLink ON tEpisodeLink.[EntityType] = 3 AND tEpisodeLink.[EntityId] = [uidApptID]
			WHERE a.[wStatus] IN (2, 3, 5) /* arrived, completed, seated */ 
			GROUP BY [Date], [dentist], ISNULL([clinicCode], 'UDH'), [ridPatient], [EpisodeId]) x
	INNER JOIN APPT6 tAppointment ON tAppointment.[MigrationSourceId] = x.[MigrationSourceId]
