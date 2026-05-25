DROP PROCEDURE dbo.spSaludMigration_AlterTableNonClusteredIndex
DROP PROCEDURE dbo.spSaludMigration_AllocationOpenInvoicesAndPayments
DROP PROCEDURE dbo.spSaludMigration_CreateAllocation
DROP PROCEDURE dbo.spSaludMigration_GetNextRecordNumIdOnly
DROP FUNCTION dbo.fnSaludMigration_RTF2TXT
DROP FUNCTION dbo.fnSaludMigration_GetMouthArea
DROP FUNCTION dbo.fnSaludMigration_GetMouthAreaSurface
DROP FUNCTION dbo.fnSaludMigration_GetToothText
GO

-- delete any clinics that came from the target database - we don't want to copy them back
DELETE FROM dbo.CLINIC WHERE [MigrationSourceId] IS NULL
GO

-- delete any patient type 1 that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.DEBTTYPE') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.DEBTTYPE WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the patients step didn't run, so delete all the patient
	-- type 1 from the source database so that they're not copied back
	DELETE FROM dbo.DEBTTYPE
GO

-- delete any waitlist types that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.WaitlistType') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.WaitlistType WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the waitlist types step didn't run, so delete all the waitlist
	-- types from the source database so that they're not copied back
	DELETE FROM dbo.WaitlistType
GO

-- delete any waitlist priorities that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.WaitlistPriority') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.WaitlistPriority WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the waitlist types step didn't run, so delete all the waitlist
	-- priorities from the source database so that they're not copied back
	DELETE FROM dbo.WaitlistPriority
GO

-- delete any recall types that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.RecallType') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.RecallType WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the recall types step didn't run, so delete all the recall
	-- types from the source database so that they're not copied back
	DELETE FROM dbo.RecallType
GO

-- delete any treatment needs that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.TreatmentNeed') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.TreatmentNeed WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the treatment needs step didn't run, so delete all the 
	-- treatment needs from the source database so that they're not copied back
	DELETE FROM dbo.TreatmentNeed
GO

-- delete any order types that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.OrderTypeEntity') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.OrderTypeEntity WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the radiology step didn't run, so delete all the 
	-- order types from the source database so that they're not copied back
	DELETE FROM dbo.OrderTypeEntity
GO

-- delete any academic roles that came from the target database - we don't want to copy them back
IF EXISTS (SELECT 1 FROM sys.columns WHERE [object_id] = OBJECT_ID('dbo.AcademicRole') AND [name] = 'MigrationSourceId')
    EXEC sp_executesql N'DELETE FROM dbo.AcademicRole WHERE [MigrationSourceId] IS NULL'
ELSE
	-- there is no migration source id column - the academic role step didn't run, so delete all the 
	-- academic roles from the source database so that they're not copied back
	DELETE FROM dbo.AcacdemicRole
GO

-- renumber all the encounter numbers
WITH RenumberedEncounters AS (
    SELECT [EpisodeId], [Id], ROW_NUMBER() OVER (PARTITION BY [EpisodeId] ORDER BY [EncounterDate]) AS [NewEncounterNumber]
    FROM dbo.Encounter)
UPDATE tEncounter
	SET tEncounter.[EncounterNumber] = r.[NewEncounterNumber]
	FROM dbo.Encounter tEncounter
	INNER JOIN RenumberedEncounters r ON tEncounter.[Id] = r.[Id]
GO


-- set the initiating link field of the episode links only for the earliest episode with a given episode number
CREATE TABLE #EpisodeEntities ([RowNumber] INT, [EpisodeLinkId] UNIQUEIDENTIFIER, [EpisodeId] UNIQUEIDENTIFIER,
	[EntityType] INT, [EntityGuid] UNIQUEIDENTIFIER, [EntityId] VARCHAR(25) COLLATE DATABASE_DEFAULT, [EntityDate] DATETIME)

INSERT INTO #EpisodeEntities
	SELECT ROW_NUMBER() OVER (PARTITION BY [EpisodeId] ORDER BY [entityDate]),
		[EpisodeLinkId], [EpisodeId], [EntityType], [EntityGuid], [EntityId], [EntityDate]
	FROM
	(
		SELECT el.[Id] AS EpisodeLinkId, el.[EpisodeId], [EntityType], NULL AS EntityGuid, a.[uidApptId] AS EntityId,
				CAST(a.[AppointmentCreatedDateTime] AS DATETIME) AS EntityDate
			FROM dbo.EpisodeLink AS el
			INNER JOIN dbo.APPT6 AS a ON el.[EntityType] = 3 AND el.[EntityId] = a.[uidApptID]
		UNION ALL
			SELECT el.[Id] AS EpisodeLinkId, el.[EpisodeId], [EntityType], NULL AS EntityGuid, r.[RecordNum] AS EntityId,
				r.[CreatedDate] AS EntityDate
			FROM dbo.EpisodeLink AS el
			INNER JOIN dbo.RECALL r ON el.[EntityType] = 2 AND el.[EntityId] = r.[RecordNum]
		UNION ALL
			SELECT el.[Id] AS EpisodeLinkId, el.[EpisodeId], [EntityType], w.[Id] AS EntityGuid, NULL AS EntityId,
				w.[DateListed] AS EntityDate
			FROM dbo.EpisodeLink AS el
			INNER JOIN dbo.WaitlistEntry AS w ON el.[EntityType] = 1 AND el.[EntityGuid] = w.[Id]
	) ee

UPDATE el SET [InitiatingLink] = 1
	FROM dbo.EpisodeLink AS el
	INNER JOIN #EpisodeEntities ee ON ee.[EpisodeLinkId] = el.[id] AND ee.[RowNumber] = 1

DROP TABLE #EpisodeEntities


-- set the order for all treatment
;WITH RenumberedChartItems AS (
    SELECT [CourseOfTreatmentVisitId], [Id], ROW_NUMBER() OVER (PARTITION BY [CourseOfTreatmentVisitId] ORDER BY [CreatedDate]) AS [NewOrder]
    FROM dbo.ChartPatientItem
	WHERE [ChartType] = 0 /* eChartItemType.Treatment */)
UPDATE tChartPatientItem
	SET tChartPatientItem.[Order] = r.[NewOrder]
	FROM dbo.ChartPatientItem AS tChartPatientItem
	INNER JOIN RenumberedChartItems r ON tChartPatientItem.[Id] = r.[Id]
	