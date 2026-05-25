-- Waitlist Reasons


DELETE FROM dbo.WaitlistPurgeReason
IF COL_LENGTH('dbo.WaitlistPurgeReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.WaitlistPurgeReason ADD [MigrationSourceId] VARCHAR(1) DEFAULT NULL END
GO

DELETE FROM dbo.WaitlistRemovalReason
IF COL_LENGTH('dbo.WaitlistRemovalReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.WaitlistRemovalReason ADD [MigrationSourceId] VARCHAR(1) DEFAULT NULL END
GO

DELETE FROM dbo.RecallRemovalReason
IF COL_LENGTH('dbo.RecallRemovalReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RecallRemovalReason ADD [MigrationSourceId] VARCHAR(1) DEFAULT NULL END
GO

/*
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)


-- waitlist purge reasons
INSERT INTO dbo.WaitlistPurgeReason ([Id], [CreatedDate], [Deleted], [Description], [ActiveStatus], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, [REASON_CODE] + ' - ' + [REASON_DESC],
		0 /* active */, [REASON_CODE]
	FROM dbo.DHS_PAT_DISCHARGE_REASON


-- waitlist removal reasons
INSERT INTO dbo.WaitlistRemovalReason ([Id], [CreatedDate], [Deleted], [Code], [Description], [CreateCareOffer],
		[ActiveStatus], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, [REASON_CODE], [REASON_DESC], 0,
		0 /* active */, [REASON_CODE]
	FROM dbo.DHS_PAT_DISCHARGE_REASON


-- recall removal reasons
INSERT INTO dbo.RecallRemovalReason ([Id], [CreatedDate], [Deleted], [Code], [Description], [CreateCareOffer],
		[ActiveStatus], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, [REASON_CODE], [REASON_DESC], 0,
		0 /* active */, [REASON_CODE]
	FROM dbo.DHS_PAT_DISCHARGE_REASON
*/