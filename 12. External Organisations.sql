-- External Organisation & External Contact

/*
             ----------------------------                      -------------------------
             |                          |                      |                       |
             v                          v                      v                       v
            [Id]            [ExternalOrganisationId]  [ExternalContactId]             [Id]
     ExternalOrganisation          ExternalOrganisationContactLink              ExternalContact

        DHS_PRACTICES                  DHS_GPGDP_PRACTICE_LINK                 DHS_PRACTITIONERS
       [PRACTICE_CODE]             [PRACTICE_CODE]  [GPGDP_CODE]       [GPGDP_CODE]  [IS_GP]  [IS_GDP]
	         ^                           ^               ^                  ^
			 |                           |               |                  |
			 -----------------------------               --------------------
*/


IF COL_LENGTH('dbo.ExternalOrganisation', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ExternalOrganisation ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.ExternalOrganisation WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ExternalContact', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ExternalContact ADD [MigrationSourceId] VARCHAR(12) DEFAULT NULL END
GO
DELETE FROM dbo.ExternalContact WHERE [MigrationSourceId] IS NOT NULL
GO
IF COL_LENGTH('dbo.ExternalContact', 'SaludGeneralNotes') IS NULL BEGIN ALTER TABLE dbo.ExternalContact ADD [SaludGeneralNotes] NVARCHAR(200) DEFAULT NULL END
GO

IF COL_LENGTH('dbo.ExternalOrganisationContactLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ExternalOrganisationContactLink ADD [MigrationSourceId] VARCHAR(8) DEFAULT NULL END
GO
DELETE FROM dbo.ExternalOrganisationContactLink WHERE [MigrationSourceId] IS NOT NULL

IF COL_LENGTH('dbo.TagAssignment', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.TagAssignment ADD [MigrationSource3Id] VARCHAR(36) DEFAULT NULL END
GO
DELETE FROM dbo.TagAssignment WHERE [MigrationSource3Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.PhysicalAddress', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PhysicalAddress ADD [MigrationSource2Id] VARCHAR(12) DEFAULT NULL END
GO
DELETE FROM dbo.PhysicalAddress WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.ExternalContactPhysicalAddressLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ExternalContactPhysicalAddressLink ADD [MigrationSourceId] VARCHAR(36) DEFAULT NULL END
GO
DELETE FROM dbo.ExternalContactPhysicalAddressLink WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ExternalOrganisationPhysicalAddressLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ExternalOrganisationPhysicalAddressLink ADD [MigrationSourceId] VARCHAR(36) DEFAULT NULL END
GO
DELETE FROM dbo.ExternalOrganisationPhysicalAddressLink WHERE [MigrationSourceId] IS NOT NULL
GO


-- external organisations
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @name AS VARCHAR(30), @code AS VARCHAR(50), @address1 AS VARCHAR(60), @address2 AS VARCHAR(60),
	@address3 AS VARCHAR(120), @city AS VARCHAR(60), @state AS VARCHAR(60), @country AS VARCHAR(5), @postcode AS VARCHAR(50),
	@phone AS VARCHAR(50), @fax AS VARCHAR(50), @email AS VARCHAR(30)
DECLARE cursorPractices CURSOR FOR
	SELECT [NAME], [PRACTICE_CODE], [ADDRESS1], [ADDRESS2], [ADDRESS3], [CITY], [STATE], [COUNTRY], [POSTCODE],
		[PHONE], [FAX], [EMAIL]
	FROM dbo.DHS_PRACTICES
OPEN cursorPractices

FETCH NEXT FROM cursorPractices INTO @name, @code, @address1, @address2, @address3, @city, @state,
	@country, @postcode, @phone, @fax, @email

WHILE @@FETCH_STATUS = 0
BEGIN
	DECLARE @externalOrganisationId AS UNIQUEIDENTIFIER = NEWID()
	DECLARE @description AS NVARCHAR(256) = @name
	IF @name <> @code
		SET @description += ' (' + @code + ')'
	INSERT INTO dbo.ExternalOrganisation ([Id], [ReferenceCode], [Description], [Phone], [Fax], [Email], [MigrationSourceId])
		VALUES (@externalOrganisationId, @code, @description, RTRIM(LEFT(@phone, 32)), RTRIM(LEFT(@fax, 32)), @email, @code)
	
	DECLARE @physicalAddressId AS UNIQUEIDENTIFIER = NEWID()
	INSERT INTO dbo.PhysicalAddress ([Id], [Address1], [Address2], [Area1], [Area2], [Area3], [code1], [Country],
			[MigrationSource2Id])
		VALUES (@physicalAddressId, @address1, @address2, @address3, @city, @state, @postcode, @country, @code)

	INSERT INTO dbo.ExternalOrganisationPhysicalAddressLink ([EntityId], [PhysicalAddressId], [PhysicalAddressType],
			[MigrationSourceId])
		VALUES (@externalOrganisationId, @physicalAddressId, 0 /* ePhysicalAddressType.PhysicalAddress */, @code)

	FETCH NEXT FROM cursorPractices INTO @name, @code, @address1, @address2, @address3, @city, @state,
		@country, @postcode, @phone, @fax, @email
END

CLOSE cursorPractices
DEALLOCATE cursorPractices
GO


-- external contacts
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @code AS VARCHAR(12), @title AS VARCHAR(20), @firstName AS VARCHAR(30), @lastName AS VARCHAR(30),
	@address1 AS VARCHAR(60), @address2 AS VARCHAR(60), @address3 AS VARCHAR(120), @city AS VARCHAR(60),
	@postcode AS VARCHAR(10), @phone AS VARCHAR(15), @country AS VARCHAR(20), @email AS VARCHAR(30),
	@notes AS VARCHAR(255)
DECLARE cursorPractitioners CURSOR FOR
	SELECT [GPGDP_CODE], [TITLE], [FIRST_NAME], [SURNAME], [HOME_ADDRESS1], [HOME_ADDRESS2], [HOME_ADDRESS3], [HOME_CITY],
		[HOME_COUNTRY], [HOME_POSTCODE], [HOME_PHONE], [EMAIL], [GENERAL_NOTES]
	FROM dbo.DHS_PRACTITIONERS
OPEN cursorPractitioners

FETCH NEXT FROM cursorPractitioners INTO @code, @title, @firstName, @lastName, @address1, @address2, @address3,
	@city, @country, @postcode, @phone, @email, @notes

WHILE @@FETCH_STATUS = 0
BEGIN
	DECLARE @externalContactId AS UNIQUEIDENTIFIER = NEWID()
	INSERT INTO dbo.ExternalContact ([Id], [CreatedDate], [Deleted], [Code], [Title], [FirstName], [LastName],
			[Phone], [Email], [ActiveStatus], [SaludGeneralNotes], [MigrationSourceId])
		VALUES (@externalContactId, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, @code, @title,
			@firstName, @lastName, @phone, @email, 0 /* active */, @notes, @code)

	-- Cardiff data has no addresses for external contacts - seems pointless to insert nulls
	IF @address1 IS NOT NULL OR @address2 IS NOT NULL OR @address3 IS NOT NULL OR @city IS NOT NULL OR @country IS NOT NULL OR @postcode IS NOT NULL
	BEGIN
		DECLARE @physicalAddressId AS UNIQUEIDENTIFIER = NEWID()
		INSERT INTO dbo.PhysicalAddress ([Id], [Address1], [Address2], [Area1], [Area2], [Area3], [code1],
				[MigrationSource2Id])
			VALUES (@physicalAddressId, @address1, @address2, @address3, @city, @country, @postcode, @code)

		INSERT INTO dbo.ExternalContactPhysicalAddressLink ([EntityId], [PhysicalAddressId], [PhysicalAddressType],
				[MigrationSourceId])
			VALUES (@externalContactId, @physicalAddressId, 0 /* ePhysicalAddressType.PhysicalAddress */, @code)
 	END

	FETCH NEXT FROM cursorPractitioners INTO @code, @title, @firstName, @lastName, @address1, @address2, @address3,
		@city, @country, @postcode, @phone, @email, @notes
END

CLOSE cursorPractitioners
DEALLOCATE cursorPractitioners
GO


-- external organisation contact link
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
INSERT INTO dbo.ExternalOrganisationContactLink ([ExternalOrganisationId], [ExternalContactId], [MigrationSourceId])
	SELECT tOrganisation.[Id], tContact.[Id], sLink.[GPGDP_CODE]
	FROM dbo.DHS_GPGDP_PRACTICE_LINK AS sLink
	INNER JOIN dbo.ExternalOrganisation AS tOrganisation ON tOrganisation.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sLink.[PRACTICE_CODE]
	INNER JOIN dbo.ExternalContact AS tContact ON tContact.[Code] COLLATE DATABASE_DEFAULT = sLink.[GPGDP_CODE]


-- doctor tags for external contacts and external organisations
DECLARE @medicalDoctorTagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag
	WHERE [Category] = 5 /* eTagType.ContactType */ AND [Name] = 'Medical Doctor' AND [Deleted] = 0)
IF @medicalDoctorTagId IS NULL
BEGIN
	SET @medicalDoctorTagId = NEWID()
	INSERT INTO dbo.Tag ([Id], [Name], [Category])
		VALUES (@medicalDoctorTagId, 'Medical Doctor', 5 /* eTagType.ContactType */)
END

INSERT INTO dbo.TagAssignment ([TagId], [EntityId], [MigrationSource3Id])
	SELECT @medicalDoctorTagId, tExternalContact.[Id], sPractitioners.[GPGDP_CODE]
	FROM dbo.ExternalContact AS tExternalContact
	INNER JOIN dbo.DHS_PRACTITIONERS AS sPractitioners ON sPractitioners.[GPGDP_CODE] = tExternalContact.[Code] COLLATE DATABASE_DEFAULT
	WHERE sPractitioners.[IS_GP] = -1

INSERT INTO dbo.TagAssignment ([TagId], [EntityId], [MigrationSource3Id])
	SELECT @medicalDoctorTagId, tExternalOrganisation.[Id], sPractices.[PRACTICE_CODE]
	FROM dbo.ExternalOrganisation AS tExternalOrganisation
	INNER JOIN dbo.DHS_PRACTICES AS sPractices ON sPractices.[PRACTICE_CODE] = tExternalOrganisation.[ReferenceCode] COLLATE DATABASE_DEFAULT
	WHERE sPractices.[IS_GP] = -1

-- general dentist tags for external contacts and external organisations
DECLARE @generalDentistTagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag
	WHERE [Category] = 5 /* eTagType.ContactType */ AND [Name] = 'General Dentist' AND [Deleted] = 0)
IF @generalDentistTagId IS NULL
BEGIN
	SET @generalDentistTagId = NEWID()
	INSERT INTO dbo.Tag ([Id], [Name], [Category])
		VALUES (@generalDentistTagId, 'General Dentist', 5 /* eTagType.ContactType */)
END

INSERT INTO dbo.TagAssignment ([TagId], [EntityId], [MigrationSource3Id])
	SELECT @generalDentistTagId, tExternalContact.[Id], sPractitioners.[GPGDP_CODE]
	FROM dbo.ExternalContact AS tExternalContact
	INNER JOIN dbo.DHS_PRACTITIONERS AS sPractitioners ON sPractitioners.[GPGDP_CODE] = tExternalContact.[Code] COLLATE DATABASE_DEFAULT
	WHERE sPractitioners.[IS_GDP] = -1

INSERT INTO dbo.TagAssignment ([TagId], [EntityId], [MigrationSource3Id])
	SELECT @generalDentistTagId, tExternalOrganisation.[Id], sPractices.[PRACTICE_CODE]
	FROM dbo.ExternalOrganisation AS tExternalOrganisation
	INNER JOIN dbo.DHS_PRACTICES AS sPractices ON sPractices.[PRACTICE_CODE] = tExternalOrganisation.[ReferenceCode] COLLATE DATABASE_DEFAULT
	WHERE sPractices.[IS_GDP] = -1
