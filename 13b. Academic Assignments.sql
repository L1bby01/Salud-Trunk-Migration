-- academic assignments


IF COL_LENGTH('dbo.WaitlistEntry', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.WaitlistEntry ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.WaitlistEntry WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.Episode', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.Episode ADD [MigrationSource2Id] VARCHAR(25) DEFAULT NULL END
GO
DELETE FROM dbo.Episode WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.EpisodeLink', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.EpisodeLink ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.EpisodeLink WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicAssignment', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicAssignment ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicAssignment WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicAssignmentAudit', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicAssignmentAudit ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicAssignmentAudit WHERE [MigrationSourceId] IS NOT NULL
GO

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @dateTimeNowOffset AS DATETIMEOFFSET = Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1)

IF NOT EXISTS (SELECT 1 FROM dbo.WaitlistType WHERE [Description] = 'Patient Assignment - Transferred from Salud' AND [Deleted] = 0)
	INSERT INTO dbo.WaitlistType ([Description], [ListType], [ActiveStatus], [CreatedDate], [PriorityStatus],
			[Subclass1Status], [Subclass1CategoryStatus], [Subclass2Status], [TreatmentNeedStatus], [SuitabilityStatus])
		VALUES ('Patient Assignment - Transferred from Salud', 2 /* eWaitlistListType.Treatment */, 0, @dateTimeNowOffset,
			0 /* ePropertyRequiredStatus.Disable */, 0 /* ePropertyRequiredStatus.Disable */, 0 /* ePropertyRequiredStatus.Disable */,
			0 /* ePropertyRequiredStatus.Disable */, 2 /* ePropertyRequiredStatus.Mandatory */,
			2 /* ePropertyRequiredStatus.Mandatory */)
DECLARE @waitlistTypeId UNIQUEIDENTIFIER =
	(SELECT TOP(1) Id FROM dbo.WaitlistType WHERE [Description] = 'Patient Assignment - Transferred from Salud')

DECLARE @siteId NUMERIC(10,0) = dbo.fnSpark_GetSiteID()
DECLARE @siteIdText VARCHAR(5) = CAST(@siteId AS VARCHAR(5))
DECLARE @nextEpisodeNumber INT = 1 + (SELECT [lLastNumUsed] FROM dbo.UID WHERE [wKey] = 74 AND [SiteID] = @siteId)

SELECT sAllocation.[HOSPITAL_NO], sAllocation.[STAFF_CODE], [DATE_INITIAL], [DATE_END], r.[DESCRIPTION] AS Reason,
		[DISCIPLINE_CODE] AS WLType, tPatient.[RecordNum] AS DebtorRecordNum,
		ROW_NUMBER() OVER (ORDER BY [DATE_INITIAL]) - 1 AS RowNum
	INTO #BaseAssignments
	FROM dbo.DHS_PAT_ALLOCATION_STU AS sAllocation
	INNER JOIN dbo.DHS_STAFF AS s ON sAllocation.[STAFF_CODE] = s.[STAFF_CODE]
	LEFT JOIN dbo.DHS_PAT_ALLOC_STU_REASONS AS r ON sAllocation.[REASON] = r.[CODE]
	LEFT JOIN dbo.DEBTOR4 AS tPatient ON sAllocation.[HOSPITAL_NO] = tPatient.[code] COLLATE DATABASE_DEFAULT AND tPatient.[Deleted] = 0
	WHERE sAllocation.[DATE_END] IS NULL
		AND tPatient.[RecordNum] IS NOT NULL

SELECT [HOSPITAL_NO], [STAFF_CODE], [DATE_INITIAL], [DATE_END], [Reason], [WLType], [DebtorRecordNum],
		@waitlistTypeId AS WaitlistTypeId, NEWID() AS WaitlistId,
		CASE WHEN [WLType] IS NOT NULL THEN [Reason] + ' - ' + [WLType] ELSE [Reason] END AS WL_NOTES,
		[RowNum], (@nextEpisodeNumber + RowNum) AS EpisodeSequence
	INTO #Prepared
	FROM #BaseAssignments

INSERT INTO dbo.WaitlistEntry ([WaitlistTypeId], [CreatedDate], [PatientId], [DateListed], [DateAssigned],
		[Notes], [Clinic], [Status], [ProviderId], [ContactableShortNotice], [Id], [MigrationSource2Id])
	SELECT [WaitlistTypeId], @dateTimeNowOffset, [DebtorRecordNum], Tzdb.ConvertZone([DATE_INITIAL], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone([DATE_INITIAL], @timezone, @timezone, 1, 1), [WL_NOTES], NULL,
		CASE WHEN [DATE_END] IS NOT NULL AND [DATE_END] <= GETDATE() THEN 2 /* WaitlistStatus.Complete */ ELSE 1 /* WaitlistStatus.Assigned */ END,
		[STAFF_CODE], 0, [WaitlistId], [HOSPITAL_NO]
	FROM #Prepared

SELECT p.[DebtorRecordNum], MIN(p.[RowNum]) AS RowNumForEpisode
	INTO #NewEpisodes
	FROM #Prepared AS p
	LEFT JOIN dbo.Episode AS tEpisode ON tEpisode.[PatientId] = p.[DebtorRecordNum]
	WHERE tEpisode.[Id] IS NULL
	GROUP BY p.[DebtorRecordNum]

INSERT INTO dbo.Episode ([CreatedDate], [PatientId], [EpisodeNumber], [MigrationSource2Id])
	SELECT @dateTimeNowOffset, ne.[DebtorRecordNum],
		(REPLICATE('0', 10 - LEN(CAST(@nextEpisodeNumber + ne.[RowNumForEpisode] AS VARCHAR(20))))
			+ CAST(@nextEpisodeNumber + ne.[RowNumForEpisode] AS VARCHAR(20)) + ':01074:'
			+ REPLICATE('0', 5 - LEN(@siteIdText)) + @siteIdText), ne.[DebtorRecordNum]
	FROM #NewEpisodes AS ne

INSERT INTO dbo.EpisodeLink ([EpisodeId], [EntityType], [EntityGuid], [InitiatingLink], [MigrationSource2Id])
	SELECT e.[Id], 1 /* eEntityType.Waitlist */, p.[WaitlistId], 0, p.[HOSPITAL_NO]
	FROM #Prepared AS p
	CROSS APPLY (
		SELECT TOP (1) [Id] FROM dbo.Episode WHERE [PatientId] = p.[DebtorRecordNum] ORDER BY [Id] DESC
	) e

CREATE TABLE #AssignmentMap (
	AssignmentId UNIQUEIDENTIFIER,
	WaitlistEntryId UNIQUEIDENTIFIER
)

INSERT INTO dbo.AcademicAssignment ([CreatedDate], [AssignedDate], [ProviderId], [PatientId],
		[WaitlistEntryId], [Status], [Notes], [ProcessingUserCode], [MigrationSourceId])
	OUTPUT inserted.[Id], inserted.[WaitlistEntryId]
	INTO #AssignmentMap ([AssignmentId], [WaitlistEntryId])
	SELECT Tzdb.ConvertZone(p.[DATE_INITIAL], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone(p.[DATE_INITIAL], @timezone, @timezone, 1, 1), p.[STAFF_CODE], p.[DebtorRecordNum],
		p.[WaitlistId], CASE WHEN p.[DATE_END] IS NOT NULL AND p.[DATE_END] <= GETDATE() THEN 1 ELSE 0 END,
		p.[WL_NOTES], 'TITANIUMAGENT', p.[HOSPITAL_NO]
	FROM #Prepared AS p

INSERT INTO dbo.AcademicAssignmentAudit ([CreatedDate], [UserId], [AssignmentId], [Status], [ProviderId],
		[Note], [MigrationSourceId])
	SELECT Tzdb.ConvertZone(p.[DATE_INITIAL], @timezone, @timezone, 1, 1), 'TITANIUMAGENT', am.[AssignmentId],
		CASE WHEN p.[DATE_END] IS NOT NULL AND p.[DATE_END] <= GETDATE() THEN 1 ELSE 0 END,
		p.[STAFF_CODE], 'Transferred from Salud', p.[HOSPITAL_NO]
	FROM #Prepared AS p
	INNER JOIN #AssignmentMap AS am ON am.[WaitlistEntryId] = p.[WaitlistId]

UPDATE tPatient
	SET tPatient.[wPatientStatus] = 2
	FROM dbo.DEBTOR4 AS tPatient
	INNER JOIN (SELECT DISTINCT [DebtorRecordNum] FROM #Prepared) AS p ON tPatient.[RecordNum] = p.[DebtorRecordNum]
	WHERE tPatient.[Deleted] = 0

DECLARE @episodesInserted INT = (SELECT COUNT(*) FROM #NewEpisodes)
SET @nextEpisodeNumber = @nextEpisodeNumber + @episodesInserted
UPDATE dbo.UID
	SET [lLastNumUsed] = @nextEpisodeNumber
	WHERE [wKey] = 74 AND [SiteID] = @siteId

DROP TABLE IF EXISTS #BaseAssignments
DROP TABLE IF EXISTS #Prepared
DROP TABLE IF EXISTS #NewEpisodes
DROP TABLE IF EXISTS #AssignmentMap
