-- Episodes


IF COL_LENGTH('dbo.Episode', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.Episode ADD [MigrationSourceId] VARCHAR(36) DEFAULT NULL END
GO
DELETE FROM dbo.Episode WHERE [MigrationSourceId] IS NOT NULL
GO

DECLARE @highestEpisodeNumber AS INT = (SELECT TOP 1 [EPISODE_NO] FROM dbo.DHS_EPISODE_HEADER ORDER BY [EPISODE_NO] DESC)
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ()

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

INSERT INTO dbo.Episode ([CreatedDate], [Deleted], [EpisodeNumber], [Created], [Status], [ChartModel], [InitialContact],
		[UserId], [PatientId], [MigratedDescription], [MigrationSourceId])
	SELECT Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0,
		([EPISODE_NO] + ':01074:' + REPLICATE('0', 5 - LEN(CAST(@siteId AS VARCHAR(5)))) + CAST(@siteId AS VARCHAR(5))) AS [RecordNum],
		Tzdb.ConvertZone([EPISODE_DATE], @timezone, @timezone, 1, 1),
		CASE WHEN [EPISODE_STATUS] = 'CL' THEN 1 /* closed */ ELSE 0 /* active */ END, 0 /* patient */, 1 /* self-referral */,
		'MIGRATION', tPatient.[RecordNum], [DESCRIPTION], [EPISODE_NO]
	FROM dbo.DHS_EPISODE_HEADER AS sEpisodeHeader
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sEpisodeHeader.[HOSPITAL_NO]
	WHERE [EPISODE_STATUS] IS NOT NULL

UPDATE dbo.UID SET [lLastNumUsed] = @highestEpisodeNumber
	WHERE [Deleted] = 0 AND [wKey] = 74 /* episode */ AND [SiteID] = @siteId
