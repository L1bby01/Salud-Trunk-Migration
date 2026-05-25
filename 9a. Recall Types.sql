-- Recall Types


IF COL_LENGTH('dbo.RecallType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RecallType ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.RecallType WHERE [MigrationSourceId] IS NOT NULL
GO

-- recall types are only migrated if there were no recall types provided by the target database
IF (SELECT COUNT(1) FROM dbo.RecallType) = 0
BEGIN
	DECLARE @siteId NUMERIC(10,0) = dbo.fnSpark_GetSiteID();
	DECLARE @effectiveDate DATETIME = DATEADD(DAY, -1, CONVERT(DATE, GETDATE()));

	DECLARE @RecallSource TABLE
	(
		RowNum INT NOT NULL PRIMARY KEY,
		RecallTypeCode NVARCHAR(40),
		MigrationSourceId VARCHAR(4)
	)

	INSERT INTO @RecallSource ([RowNum], [RecallTypeCode], [MigrationSourceId])
		SELECT ROW_NUMBER() OVER (ORDER BY [Description], [Code]) AS rn, [Description], [Code]
		FROM
		(
			SELECT DISTINCT s.[Description], s.[CODE]
			FROM dbo.DHS_WAITING_LISTS AS s
			INNER JOIN dbo.DHS_WAITING_LISTS_TYPE AS t ON t.[CODE] = s.[TYPE]
			LEFT JOIN RecallType rt on rt.recalltypecode = s.[Description]
			WHERE t.[IS_RECALL] = '-1' and rt.RecordNum is null
		) AS src

	INSERT INTO dbo.RecallType ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime],
			[recalltypecode], [lDefaultInterval], [dtEffectiveDate], [MigrationSourceId])
		SELECT 
			RIGHT(REPLICATE('0',10) + CAST([RowNum] AS VARCHAR(10)), 10) + ':00218:' + RIGHT(REPLICATE('0',5)
				+ CAST(@siteId AS VARCHAR(5)), 5) AS RecordNum,
			@siteId, 0, GETDATE(), GETDATE(), [RecallTypeCode], 12, @effectiveDate, [MigrationSourceId]
		FROM @RecallSource
		ORDER BY [RowNum]

	UPDATE dbo.FILEINFO
		SET [NextRecordNum] = (SELECT ISNULL(MAX([RowNum]), 0) + 1 FROM @RecallSource)
		WHERE [FileName] = 'RecallType' AND [lSiteID] = @siteId
END

/*
-- representative data from this migration - run this before and after making any optimisations, outputting
-- 'results to file', then compare the before and after files to verify that the optimisation hasn't
-- introduced any changes to the data

SELECT [recalltypecode], [lDefaultInterval], [dtEffectiveDate], [MigrationSourceId]
	FROM dbo.RecallType
	ORDER BY [MigrationSourceId]
*/