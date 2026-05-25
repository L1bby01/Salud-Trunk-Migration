-- Referral Reasons


IF COL_LENGTH('dbo.ReferralPrimaryReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ReferralPrimaryReason ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.ReferralPrimaryReason WHERE [MigrationSourceId] IS NOT NULL

INSERT INTO dbo.ReferralPrimaryReason ([Description], [ActiveStatus], [MigrationSourceId])
	SELECT [DESCRIPTION], 0, [CODE]
	FROM dbo.DHS_REFERRAL_REASONS
