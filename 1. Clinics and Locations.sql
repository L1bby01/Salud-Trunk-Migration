-- Clinics and Locations


IF COL_LENGTH('dbo.ClinicCodeIndex', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ClinicCodeIndex ADD [MigrationSourceId] VARCHAR(11) DEFAULT NULL END
GO
DELETE FROM dbo.ClinicCodeIndex WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.CLINIC', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CLINIC ADD [MigrationSourceId] VARCHAR(11) DEFAULT NULL END
GO
DELETE FROM dbo.CLINIC WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PhysicalAddress', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PhysicalAddress ADD [MigrationSourceId] VARCHAR(5) DEFAULT NULL END
GO
DELETE FROM dbo.PhysicalAddress WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ClinicPhysicalAddressLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ClinicPhysicalAddressLink ADD [MigrationSourceId] VARCHAR(11) DEFAULT NULL END
GO
DELETE FROM dbo.ClinicPhysicalAddressLink WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.CLINICPHYSICAL', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CLINICPHYSICAL ADD [MigrationSourceId] VARCHAR(5) DEFAULT NULL END
GO
DELETE FROM dbo.CLINICPHYSICAL WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PhysicalLocationPhysicalAddressLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PhysicalLocationPhysicalAddressLink ADD [MigrationSourceId] VARCHAR(11) DEFAULT NULL END
GO
DELETE FROM dbo.PhysicalLocationPhysicalAddressLink WHERE [MigrationSourceId] IS NOT NULL
GO


-- clinics
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ()
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

-- correct the next record number to account for records that were from the target database
DECLARE @maxExistingRecordNumber AS INT = 0
IF (SELECT COUNT(1) FROM dbo.CLINIC) > 0
	SET @maxExistingRecordNumber = (SELECT MAX(CAST(LEFT([RecordNum], 10) AS INT)) FROM dbo.CLINIC)
UPDATE dbo.FILEINFO SET [NextRecordNum] = @maxExistingRecordNumber
	WHERE [FileName] = 'CLINIC' AND [lSiteID] = @siteId

DECLARE @nextClinicRid AS VARCHAR(25)
DECLARE @code AS VARCHAR(5), @description AS VARCHAR(70), @addressLine1 AS VARCHAR(60), @addressLine2 AS VARCHAR(60),
	@addressLine3 AS VARCHAR(120), @city AS VARCHAR(60), @county AS VARCHAR(60), @postcode AS VARCHAR(10),
	@areaCode AS VARCHAR(6), @telephone AS VARCHAR(15), @billAddressLine1 AS VARCHAR(60), @billAddressLine2 AS VARCHAR(60),
	@billAddressLine3 AS VARCHAR(120), @billCity AS VARCHAR(60), @billCounty AS VARCHAR(60), @billPostcode AS VARCHAR(10),
	@billAreaCode AS VARCHAR(6), @billPhone AS VARCHAR(15)

DECLARE curLocation CURSOR FOR 
SELECT [LOCATION_CODE], [LONG_DESC], [ADDRESS_LINE1], [ADDRESS_LINE2], [ADDRESS_LINE3], [CITY], [COUNTY], [POSTCODE],
		[AREA_CODE], [TELEPHONE], [BILL_ADDRESS1], [BILL_ADDRESS2], [BILL_ADDRESS3], [BILL_CITY], [BILL_COUNTY],
		[BILL_POSTCODE], [BILL_AREA_CODE], [BILL_TELEPHONE]
	FROM dbo.DHS_LOCATIONS AS sLocation
	LEFT JOIN dbo.CLINIC AS tClinic ON tClinic.[code] = sLocation.[LOCATION_CODE]
	WHERE tClinic.[code] IS NULL

OPEN curLocation

FETCH NEXT FROM curLocation INTO @code, @description, @addressLine1, @addressLine2, @addressLine3, @city, @county,
	@postcode, @areaCode, @telephone, @billAddressLine1, @billAddressLine2, @billAddressLine3, @billCity,
	@billCounty, @billPostcode, @billAreaCode, @billPhone
WHILE @@FETCH_STATUS = 0
BEGIN
	DECLARE @address1 AS NVARCHAR(120) = LTRIM(RTRIM(COALESCE(@addressLine1, '')))
	IF LEN(@address1) > 0 AND LEN(@addressLine2) > 0
		SET @address1 += ', '
	SET @address1 += COALESCE(LTRIM(RTRIM(@addressLine2)), '')
	DECLARE @address2 AS NVARCHAR(120) = LTRIM(RTRIM(COALESCE(@addressLine1,'')))
	IF LEN(@address2) > 0 AND LEN(@county) > 0
		SET @address2 += ', '
	SET @address2 += LTRIM(RTRIM(COALESCE(@county, '')))
	IF LEN(@address2) > 0 AND LEN(@areaCode) > 0
		SET @address2 += ' ('
	SET @address2 += LTRIM(RTRIM(COALESCE(@areaCode, '')))
	IF LEN(@address2) > 0 AND LEN(@areaCode) > 0
		SET @address2 += ')'

	DECLARE @billAddress1 AS NVARCHAR(120) = LTRIM(RTRIM(COALESCE(@billAddressLine1, '')))
	IF LEN(@billAddress1) > 0 AND LEN(@billAddressLine2) > 0
		SET @billAddress1 += ', '
	SET @billAddress1 += LTRIM(RTRIM(COALESCE(@billAddressLine2, '')))
	DECLARE @billAddress2 AS NVARCHAR(120) = LTRIM(RTRIM(COALESCE(@billAddressLine3, '')))
	IF LEN(@billAddress2) > 0 AND LEN(@billCity) > 0
		SET @billAddress2 += ', '
	SET @billAddress2 += LTRIM(RTRIM(COALESCE(@billCity, '')))
	IF LEN(@billAddress2) > 0 AND LEN(@billCounty) > 0
		SET @billAddress2 += ', '
	SET @billAddress2 += LTRIM(RTRIM(COALESCE(@billCounty, '')))
	IF LEN(@billAddress2) > 0 AND LEN(@billAreaCode) > 0
		SET @billAddress2 += ', '
	SET @billAddress2 += LTRIM(RTRIM(COALESCE(@billAreaCode, '')))
	IF LEN(@billAddress2) > 0 AND LEN(@billPostcode) > 0
		SET @billAddress2 += ' '
	SET @billAddress2 += LTRIM(RTRIM(COALESCE(@billPostcode, '')))
	IF LEN(@billAddress2) > 0 AND LEN(@billPhone) > 0
		SET @billAddress2 += ', phone: '
	SET @billAddress2 += LTRIM(RTRIM(COALESCE(@billPhone, '')))

	EXECUTE dbo.spSpark_GetNextRecordNum 'CLINIC', @nextClinicRid OUTPUT
	DECLARE @clinicId AS UNIQUEIDENTIFIER = NEWID()
	INSERT INTO dbo.CLINIC ([Id], [RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [code], [description],
			[phone], [MigrationSourceId])
		VALUES (@clinicId, @nextClinicRid, @siteId, 0 /* active */, GETDATE(), GETDATE(), @code, @description,
			@telephone, @code)

	-- physical address
	IF LEN(@address1) > 0 OR LEN(@address2) > 0
	BEGIN
		DECLARE @physicalAddressId AS UNIQUEIDENTIFIER = NEWID()
		INSERT INTO dbo.PhysicalAddress ([Id], [Address1], [Address2], [Area1], [Code1], [MigrationSourceId])
			VALUES (@physicalAddressId, @address1, @address2, @city, @postcode, @code)
		INSERT INTO dbo.ClinicPhysicalAddressLink ([EntityId], [PhysicalAddressId], [PhysicalAddressType], [MigrationSourceId])
			VALUES (@clinicId, @physicalAddressId, 0 /* ePhysicalAddressType.PhysicalAddress */, @code)
	END

	-- postal address
	IF LEN(@billAddress1) > 0 OR LEN(@billAddress2) > 0
	BEGIN
		DECLARE @postalAddressId AS UNIQUEIDENTIFIER = NEWID()
		INSERT INTO dbo.PhysicalAddress ([Id], [Address1], [Address2], [MigrationSourceId])
			VALUES (@postalAddressId, @billAddress1, @billAddress2, @code)
		INSERT INTO dbo.ClinicPhysicalAddressLink ([EntityId], [PhysicalAddressId], [PhysicalAddressType], [MigrationSourceId])
			VALUES (@clinicId, @postalAddressId, 3 /* ePhysicalAddressType.PostalAddress */, @code)
	END

	INSERT INTO dbo.ClinicCodeIndex ([CreatedDate], [Deleted], [Code], [ClinicId], [MigrationSourceId])
		VALUES (Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, @code, @nextClinicRid, @code)

	FETCH NEXT FROM curLocation INTO @code, @description, @addressLine1, @addressLine2, @addressLine3, @city, @county,
		@postcode, @areaCode, @telephone, @billAddressLine1, @billAddressLine2, @billAddressLine3, @billCity,
		@billCounty, @billPostcode, @billAreaCode, @billPhone
END

CLOSE curLocation
DEALLOCATE curLocation


-- create a 'default' clinic UDH
IF NOT EXISTS (SELECT 1 FROM dbo.CLINIC WHERE [code] = 'UDH')
BEGIN
	EXECUTE dbo.spSpark_GetNextRecordNum 'CLINIC', @nextClinicRid OUTPUT
	INSERT INTO dbo.CLINIC ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [code], [description],
			[bOffSite], [bTreatmentClinic], [MigrationSourceId])
		VALUES (@nextClinicRid, @siteId, 0 /* active */, GETDATE(), GETDATE(), 'UDH', N'Université de Montréal',
			0, 0, 'UDH')

	INSERT INTO dbo.ClinicCodeIndex ([Code], [ClinicId], [CreatedDate], [MigrationSourceId])
		VALUES ('UDH', @nextClinicRid, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 'UDH')
END	
GO


-- locations
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ()
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

DECLARE @count AS INT = 0
DECLARE @nextLocationRid AS VARCHAR(25), @nextClinicLocationConnectionRid AS VARCHAR(25)
DECLARE @code AS VARCHAR(5), @shortDescription AS VARCHAR(50), @longDescription AS VARCHAR(70), @addressLine1 AS VARCHAR(60),
	@addressLine2 AS VARCHAR(60), @addressLine3 AS VARCHAR(120), @city AS VARCHAR(60), @county AS VARCHAR(60),
	@postcode AS VARCHAR(10), @areaCode AS VARCHAR(6), @phone AS VARCHAR(15), @site AS VARCHAR(4)

DECLARE curLocation CURSOR FOR 
SELECT [LOCATION_CODE], [SHORT_DESC], [LONG_DESC], [ADDRESS_LINE1], [ADDRESS_LINE2], [ADDRESS_LINE3], [CITY], [COUNTY],
		[POSTCODE], [AREA_CODE], [TELEPHONE], [SITE]
	FROM dbo.DHS_LOCATIONS l
	WHERE NOT EXISTS (SELECT 1 FROM dbo.CLINICPHYSICAL WHERE [ssCode] COLLATE DATABASE_DEFAULT = l.[LOCATION_CODE])
UNION
SELECT sLocationChair.[LOCATION_CODE], [SHORT_DESC], [LONG_DESC], [ADDRESS_LINE1], [ADDRESS_LINE2], [ADDRESS_LINE3], [CITY],
		[COUNTY], [POSTCODE], [AREA_CODE], [TELEPHONE], [SITE]
	FROM dbo.DHS_LOC_CHAIRS AS sLocationChair
	INNER JOIN dbo.DHS_LOCATIONS AS sLocation ON sLocation.[LOCATION_CODE] = sLocationChair.[LOCATION_CODE]
	WHERE NOT EXISTS (SELECT 1 FROM dbo.CLINICPHYSICAL WHERE [ssCode] COLLATE DATABASE_DEFAULT = sLocationChair.[LOCATION_CODE])

OPEN curLocation
FETCH NEXT FROM curLocation INTO @code, @shortDescription, @longDescription, @addressLine1, @addressLine2, @addressLine3,
	@city, @county, @postcode, @areaCode, @phone, @site
WHILE @@FETCH_STATUS = 0
BEGIN
	EXECUTE dbo.spSpark_GetNextRecordNum 'CLINICPHYSICAL', @nextLocationRid OUTPUT

	DECLARE @address1 AS NVARCHAR(120) = LTRIM(RTRIM(COALESCE(@addressLine1, '')))
	IF LEN(@address1) > 0 AND LEN(@addressLine2) > 0
		SET @address1 += ', '
	SET @address1 += LTRIM(RTRIM(COALESCE(@addressLine2, '')))
	DECLARE @address2 AS NVARCHAR(120) = COALESCE(@addressLine3, '')
	IF LEN(@address2) > 0 AND LEN(@county) > 0
		SET @address2 += ', '
	SET @address2 += LTRIM(RTRIM(COALESCE(@county, '')))
	IF LEN(@address2) > 0 AND LEN(@areaCode) > 0
		SET @address2 += ' ('
	SET @address2 += LTRIM(RTRIM(COALESCE(@areaCode, '')))
	IF LEN(@address2) > 0 AND LEN(@areaCode) > 0
		SET @address2 += ')'
	IF LEN(@address2) > 0 AND LEN(@phone) > 0
		SET @address2 += ', phone: '
	SET @address2 += LTRIM(RTRIM(COALESCE(@phone, '')))

	DECLARE @locationId AS UNIQUEIDENTIFIER = NEWID()
	INSERT INTO dbo.CLINICPHYSICAL ([Id], [RecordNum], [SiteID], [Deleted], [CreatedDate], [ssCode], [ssName], [ssDescription],
			[bInternal], [bChair], [TimeZone], [MigrationSourceId])
		VALUES (@locationId, @nextLocationRid, @siteId, 0, GETDATE(), @code, COALESCE(@shortDescription, @longDescription),
			COALESCE(@shortDescription, @longDescription), 1, 1, @timezone, @code)

	-- physical address
	IF LEN(@address1) > 0 OR LEN(@address2) > 0
	BEGIN
		DECLARE @physicalAddressId AS UNIQUEIDENTIFIER = NEWID()
		INSERT INTO dbo.PhysicalAddress ([Id], [Address1], [Address2], [Area1], [Code1], [MigrationSourceId])
			VALUES (@physicalAddressId, @address1, @address2, @city, @postcode, @code)
		INSERT INTO dbo.PhysicalLocationPhysicalAddressLink ([EntityId], [PhysicalAddressId], [PhysicalAddressType], [MigrationSourceId])
			VALUES (@locationId, @physicalAddressId, 0 /* ePhysicalAddressType.PhysicalAddress */, @code)
	END

	FETCH NEXT FROM curLocation INTO @code, @shortDescription, @longDescription, @addressLine1, @addressLine2, @addressLine3,
		@city, @county, @postcode, @areaCode, @phone, @site
END 

CLOSE curLocation
DEALLOCATE curLocation
