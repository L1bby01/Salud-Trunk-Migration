-- Recalls

/*

   dbo.DHS_WAITING_LIST_PRIORITIES     dbo.DHS_WAITING_LISTS_TYPE     dbo.DHS_WAITING_LISTS     dbo.DHS_WAITING_LIST_ENTRIES     dbo.DHS_WL_CASE_MIXES
        [PRIORITY] [CODE]                        [CODE]                   [TYPE] [CODE]       [WL_CODE] [PRIORITY] [CASE_TYPE]           [CODE]
            ^         ^                             ^                       ^       ^             ^         ^           ^                  ^
            |         |                             |                       |       |             |         |           |                  |
            |         |                             -------------------------       ---------------         |           --------------------
            |         |                                                                           |         |
            |         -----------------------------------------------------------------------------         |
            |                                                                                               |
            |                                                                                               |
            -------------------------------------------------------------------------------------------------
*/


IF COL_LENGTH('dbo.EpisodeLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.EpisodeLink ADD [MigrationSourceId] VARCHAR(36) DEFAULT NULL END
GO
DELETE FROM dbo.EpisodeLink WHERE [EntityType] = 2 /* eEntityType.Recall */
GO

IF COL_LENGTH('dbo.RECALL', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RECALL ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.RECALL WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RecallEvent', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RecallEvent ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.RecallEvent WHERE [MigrationSourceId] IS NOT NULL
GO

DECLARE @siteId NUMERIC(10,0) = dbo.fnSpark_GetSiteID()
UPDATE dbo.FILEINFO SET [NextRecordNum] = 0 WHERE [FileName] = 'RECALL' AND [lSiteID] = @siteId

DECLARE @timezone NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @dateTimeNow DATETIME = GETDATE()
DECLARE @dateTimeOffsetNow DATETIMEOFFSET = Tzdb.ConvertZone(@dateTimeNow, @timezone, @timezone, 1, 1)

DECLARE @nextRecallRecordNumber INT
EXECUTE dbo.spSaludMigration_GetNextRecordNumIdOnly 'RECALL', @nextRecallRecordNumber OUTPUT

-- create a table that maps the Salud Enterprise waiting list code to the Titanium recall type code
CREATE TABLE #WaitListCodeMapping
(
    SourceWaitListCode VARCHAR(4) COLLATE DATABASE_DEFAULT NOT NULL,
    TargetRecallTypeCode NVARCHAR(40) COLLATE DATABASE_DEFAULT NOT NULL
)

INSERT INTO #WaitListCodeMapping
	VALUES	('1400', N'Médecine buccale'),
			('3200', N'Prévention et parodontie (CPP)'),
			('6400', N'Endodontie'),
			('9560', N'Implantologie'),
			('9570', N'Implantologie'),
			('ORTP', N'Orthodontie 1er cycle'),
			('PEDO', N'Dentisterie pédiatrique')

CREATE TABLE #WithRecordNums
(
    [RecallRecordNum] VARCHAR(25) COLLATE DATABASE_DEFAULT NOT NULL, 
	[WaitListCode] VARCHAR(4) COLLATE DATABASE_DEFAULT NULL,
    [CreatedDate] DATETIME NULL,
    [DebtorRecordNum] VARCHAR(25) COLLATE DATABASE_DEFAULT NULL,
    [RecallDate] DATETIME NULL,
    [Clinic] VARCHAR(20) COLLATE DATABASE_DEFAULT NULL,
    [EnteredBy] VARCHAR(100) COLLATE DATABASE_DEFAULT NULL,
    [StatusCode] VARCHAR(3) COLLATE DATABASE_DEFAULT NULL,
    [RecallTypeId] VARCHAR(25) COLLATE DATABASE_DEFAULT NULL,
    [RecallNotes] NVARCHAR(255) COLLATE DATABASE_DEFAULT NULL,
    [Provider] VARCHAR(20) COLLATE DATABASE_DEFAULT NULL,
    [SaludId] VARCHAR(20) COLLATE DATABASE_DEFAULT NULL
)

;WITH SourceData AS (
    SELECT
        sWaitlist.[Description]                   AS Recall,
		sWaitlist.[CODE]                          AS WaitListCode,
        e.[HOSPITAL_NO]                           AS PatientId,
        e.[wl_number]                             AS Position,
        e.[WL_STATUS]                             AS StatusCode,
        p.[DESCRIPTION]                           AS SC1,
        cm.[DESCRIPTION]                          AS SC2,
        e.[OPERATOR_TYPE]                         AS Suitability,
        e.[WL_NOTES]                              AS RecallNotes,
        e.[CONSULTANT_TO_SEE]                     AS Provider,
        e.[LOCATION]					          AS Clinic,
        ISNULL(e.[INSERTED_BY], 'MIGRATION')      AS EnteredBy,
        e.[ENTRY_DATE]                            AS EntryDate,
        ISNULL(e.[INSERTED_DATE], e.[ENTRY_DATE]) AS CreatedDate,
        e.[STATUS_CHANGED_DATE]                   AS UpdatedDate,
        ISNULL(e.[recall_date], e.[ENTRY_DATE])   AS RecallDate,
        e.[WL_NUMBER]                             AS SaludId
    FROM dbo.DHS_WAITING_LIST_ENTRIES AS e
    INNER JOIN dbo.DHS_WAITING_LISTS AS sWaitlist ON e.[WL_CODE] = sWaitlist.[CODE]
    LEFT JOIN dbo.DHS_WAITING_LIST_PRIORITIES AS p ON e.[PRIORITY] = p.[PRIORITY] AND e.[WL_CODE] = p.[CODE]
    LEFT JOIN dbo.DHS_WL_CASE_MIXES AS cm ON e.[CASE_TYPE] = cm.[CODE]
	INNER JOIN #WaitListCodeMapping AS mapping ON mapping.[SourceWaitListCode] = sWaitlist.[CODE]
	WHERE (sWaitlist.CODE not In ('PEDO','ORTP') OR e.PRIORITY = 'RAPPEL')
),
Numbered AS (
    SELECT
        sd.*,
        ROW_NUMBER() OVER (ORDER BY sd.EntryDate, sd.SaludId) - 1 AS RowNum
    FROM SourceData sd
)
INSERT INTO #WithRecordNums ([RecallRecordNum], [CreatedDate], [DebtorRecordNum], [RecallDate], [Clinic],
		[EnteredBy], [StatusCode], [RecallTypeId], [RecallNotes], [Provider], [SaludId])
	SELECT
		(REPLICATE('0', 10 - LEN(CAST(@nextRecallRecordNumber + n.RowNum AS VARCHAR(10))))
			+ CAST(@nextRecallRecordNumber + n.RowNum AS VARCHAR(10)) + ':00217:' + REPLICATE('0', 5 - LEN(CAST(@siteId AS VARCHAR(5))))
			+ CAST(@siteId AS VARCHAR(5))) AS RecallRecordNum,
		n.[CreatedDate], d.[DebtorRecordNum], n.[RecallDate], coalesce(n.[Clinic],c.code,'UDH'), n.[EnteredBy], n.[StatusCode],
		tRecallType.[RecordNum], n.[RecallNotes], n.[Provider], n.[SaludId]
	FROM Numbered n
	JOIN #WaitListCodeMapping AS mapping ON mapping.[SourceWaitListCode] = n.[WaitListCode]
	JOIN dbo.RecallType AS tRecallType ON tRecallType.[recalltypecode] = mapping.[TargetRecallTypeCode]
	LEFT JOIN CLINIC c on c.code = 'Migration'
	OUTER APPLY (
		SELECT TOP 1 d.[RecordNum] AS DebtorRecordNum FROM dbo.DEBTOR4 AS d WHERE d.[code] = n.PatientId AND d.[Deleted] = 0
	) d

INSERT INTO dbo.RECALL ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [ridDebtor], [dtRecall],
		[clinicCode], [enteredBy], [lInterval], [wStatus], [wRiskStatus], [wApptLength], [bAudit],
		[bCancelledOnInactivation], [ridRecallType], [Notes], [provider], [MigrationSourceId])
	SELECT
		[RecallRecordNum], @siteId, 0, [CreatedDate], [CreatedDate], [DebtorRecordNum], CAST([RecallDate] AS DATE),
		[Clinic], [EnteredBy], 6,
		CASE [StatusCode]
			WHEN 'D' THEN 1
			WHEN 'W' THEN 1
			WHEN 'O' THEN 1
			WHEN 'L' THEN 1
			WHEN 'A' THEN 6
			WHEN 'R' THEN 2
			WHEN 'B' THEN 3
			WHEN 'C' THEN 5
			WHEN 'P' THEN 4
			ELSE 1
		END,
		0, 0, 0, 0, [RecallTypeId], [RecallNotes], [Provider], [SaludId]
	FROM #WithRecordNums


INSERT INTO dbo.RecallEvent ([EventBy], [EventDate], [EntityId], [EventType], [StatusFrom], [StatusTo],
		[MigrationSourceId])
	SELECT
		'MIGRATION', Tzdb.ConvertZone([CreatedDate], @timezone, @timezone, 1, 1), [RecallRecordNum],
		1 /* added */, NULL, 1 /* RecallStatus.OnRecall */, [SaludId]
	FROM #WithRecordNums


DECLARE @insertedCount INT = (SELECT COUNT(*) FROM #WithRecordNums)
UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextRecallRecordNumber + @insertedCount
	WHERE [FileName] = 'RECALL' AND [lSiteID] = @siteId;

DROP TABLE #WithRecordNums
DROP TABLE #WaitListCodeMapping

-- episode link
INSERT INTO dbo.EpisodeLink ([EpisodeId], [EntityId], [EntityGuid], [EntityType], [InitiatingLink], [MigrationSourceId])
	SELECT tEpisode.[Id], tRecall.[RecordNum], NULL, 2 /* eEntityType.Recall */, 0, sWaitlistEntry.[WL_NUMBER]
	FROM dbo.RECALL AS tRecall
	INNER JOIN dbo.DHS_WAITING_LIST_ENTRIES AS sWaitlistEntry ON tRecall.[MigrationSourceId] = sWaitlistEntry.[WL_NUMBER]
	INNER JOIN dbo.Episode AS tEpisode ON sWaitlistEntry.[EPISODE_NO] = LEFT(tEpisode.[EpisodeNumber], 10) 


/*
-- representative data from this migration - run this before and after making any optimisations, outputting
-- 'results to file', then compare the before and after files to verify that the optimisation hasn't
-- introduced any changes to the data

SELECT d4.[code], [dtRecall], [clinicCode], [enteredBy], [lInterval], [wStatus], r.[wRiskStatus], [wApptLength], [bAudit],
		[bCancelledOnInactivation], rt.[recalltypecode], [Notes], [provider], r.[MigrationSourceId]
	FROM dbo.RECALL AS r
	INNER JOIN dbo.DEBTOR4 AS d4 ON r.[ridDebtor] = d4.[RecordNum]
	LEFT JOIN dbo.RecallType AS rt ON r.[ridRecallType] = rt.[RecordNum]
	ORDER BY r.[MigrationSourceId]

SELECT [EventBy], [EventDate], r.[MigrationSourceId] AS 'Recall MigrationSourceId', [EventType], [StatusFrom], [StatusTo], re.[MigrationSourceId]
	FROM dbo.RecallEvent AS re
	INNER JOIN dbo.RECALL AS r ON re.[EntityId] = r.[RecordNum]
	ORDER BY re.[MigrationSourceId]

SELECT r.[MigrationSourceId] AS 'Recall MigrationSourceId', e.[EpisodeNumber], [EntityType], [InitiatingLink], el.[MigrationSourceId]
	FROM dbo.EpisodeLink AS el
	INNER JOIN dbo.RECALL AS r ON el.[EntityId] = r.[RecordNum]
	INNER JOIN dbo.Episode AS e ON el.[EpisodeId] = e.[Id]
	WHERE el.[EntityType] = 2 /* eEntityType.Recall */
	ORDER BY el.[MigrationSourceId]
*/
