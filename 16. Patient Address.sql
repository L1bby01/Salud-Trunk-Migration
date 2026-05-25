-- Patient Address


IF COL_LENGTH('dbo.AddressLookup', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AddressLookup ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AddressLookup WHERE [MigrationSourceId] IS NOT NULL
GO

-- patient addresses
INSERT INTO dbo.AddressLookup ([Area1], [Area2], [Area3], [Code1], [Country], [MigrationSourceId])
	SELECT [DESCRIPTION], [CITY], COALESCE([SUBCOUNTY] + ', ', '') + COALESCE([COUNTY], ''), [POSTCODE], [COUNTRY], [POSTCODE]
	FROM dbo.DHS_POST_CODES
	WHERE [POSTCODE] <> 'Postcode'	-- looks like a column header got into the data at some point in the past
