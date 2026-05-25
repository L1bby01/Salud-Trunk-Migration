-- Waitlist Suitability


IF COL_LENGTH('dbo.WaitlistSuitability', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.WaitlistSuitability ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.WaitlistSuitability WHERE [MigrationSourceId] IS NOT NULL
GO

INSERT INTO dbo.WaitlistSuitability ([Code], [Description], [MigrationSourceId])
	SELECT [CODE], [DESCRIPTION], [CODE]
	FROM dbo.DHS_WL_CASE_MIXES

