-- Users and Providers

/*
		 ----------------------------                -------------------------------------------------------              -------------------
		 |                          |                |                  |                 |                |              |                 |
		 v                          v                v                  v                 v                v              v                 v
		[Id]             [ConfigurationGroupId] [DomainUser]          [name]            [code]        [ProviderId] [ProviderRoleId]        [Id]
 ConfigurationGroup          ConfigurationGroupMembership            WINLOGON          DENTIST4             ProviderRoleLink           ProviderRoles


 DHSSYS_USERPROFILES     DHSSYS_USERS                   DHS_STAFF                       DHS_STAFF_TYPES       DHS_STAFF_CATEGORIES     DHS_STAFF_CLINIC_ROLES
	   [USERID]            [USERID]      [STAFF_CODE] [CLINIC_ROLE] [STAFF_TYPE]     [TYPE] [CATEGORY_CODE]           [CODE]                    [ROLE]
		  ^                   ^               ^             ^            ^             ^           ^                    ^                         ^
		  |                   |               |             |            |             |           |                    |                         |
		  -------------------------------------             |            ---------------           ----------------------                         |
															|                                                                                     |
															---------------------------------------------------------------------------------------
*/


IF COL_LENGTH('dbo.ProviderRoles', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ProviderRoles ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.ProviderRoles WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ProviderRoleLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ProviderRoleLink ADD [MigrationSourceId] VARCHAR(31) DEFAULT NULL END
GO
DELETE FROM dbo.ProviderRoleLink WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ProviderCategory', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ProviderCategory ADD [MigrationSourceId] VARCHAR(5) DEFAULT NULL END
GO
DELETE FROM dbo.ProviderCategory WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ProviderCategoryLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ProviderCategoryLink ADD [MigrationSourceId] VARCHAR(15) DEFAULT NULL END
GO
DELETE FROM dbo.ProviderCategoryLink WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.UserLogin', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.UserLogin ADD [MigrationSourceId] VARCHAR(15) DEFAULT NULL END
GO
DELETE FROM dbo.UserLogin WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicRole', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicRole ADD [MigrationSourceId] VARCHAR(1) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicRole WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.WINLOGON', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.WINLOGON ADD [MigrationSourceId] VARCHAR(15) DEFAULT NULL END
GO
DELETE FROM dbo.WINLOGON WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.DENTIST4', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DENTIST4 ADD [MigrationSourceId] VARCHAR(15) DEFAULT NULL END
GO
DELETE FROM dbo.DENTIST4 WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.USERPAYOR', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.USERPAYOR ADD [MigrationSourceId] VARCHAR(15) DEFAULT NULL END
GO
DELETE FROM dbo.USERPAYOR WHERE [MigrationSourceId] IS NOT NULL
GO

DELETE FROM dbo.UserClinic
GO

IF COL_LENGTH('dbo.ConfigurationGroupMembership', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ConfigurationGroupMembership ADD [MigrationSourceId] VARCHAR(30) DEFAULT NULL END
GO
DELETE FROM dbo.ConfigurationGroupMembership WHERE [MigrationSourceId] IS NOT NULL
GO

-- provider roles
INSERT INTO dbo.ProviderRoles ([Code], [Description], [Type], [MigrationSourceId])
	SELECT [TYPE], [DESCRIPTION], 0 /* eProviderExtractClassification.Dentist */, [TYPE]
	FROM dbo.DHS_STAFF_TYPES


-- provider categories
INSERT INTO dbo.ProviderCategory ([Description], [ActiveStatus], [MigrationSourceId])
	SELECT [CODE] + ' - ' + [DESCRIPTION], 0, [CODE]
	FROM dbo.DHS_STAFF_CATEGORIES


-- academic roles
INSERT INTO dbo.AcademicRole ([Description], [AppliesToStudentClinicians], [AppliesToStaff], [MigrationSourceId])
	SELECT sRole.[DESCRIPTION], CASE WHEN sRole.[IS_STUDENT] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sRole.[IS_STUDENT] <> -1 THEN 1 ELSE 0 END, sRole.[ROLE]
	FROM dbo.DHS_STAFF_CLINIC_ROLES AS sRole
	WHERE NOT EXISTS (SELECT 1 FROM dbo.AcademicRole AS tRole WHERE tRole.[Description] COLLATE DATABASE_DEFAULT = sRole.[DESCRIPTION])

-- there is a TITANIUMSCHEDULEDEVENT user in both databases - delete the one in the source database
DELETE FROM dbo.WINLOGON WHERE [name] = 'TITANIUMSCHEDULEDEVENT'


-- users and providers
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID()
DECLARE @nextProviderRecordNum AS INT = (SELECT [NextRecordNum] FROM dbo.FILEINFO WHERE [FileName] = 'DENTIST4' AND [lSiteID] = @siteId)
DECLARE @nextUserRecordNum AS INT =  (SELECT [NextRecordNum] FROM dbo.FILEINFO WHERE [FileName] = 'WINLOGON' AND [lSiteID] = @siteId)

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @dateTimeNow AS DATETIME = GETDATE()
DECLARE @dateTimeOffsetNow AS DATETIMEOFFSET = Tzdb.ConvertZone(@dateTimeNow, @timezone, @timezone, 1, 1)

DECLARE @password AS VARBINARY(64) = CONVERT(BINARY(25), '0x542E727B17B2606C89683B241C346C826368356A3683606C00', 1) -- SDT123

IF OBJECT_ID('tempdb..#ComputedUsers') IS NOT NULL
	DROP TABLE #ComputedUsers

CREATE TABLE #ComputedUsers (
	UserCode            VARCHAR(15) COLLATE DATABASE_DEFAULT,
	FirstName           VARCHAR(30) COLLATE DATABASE_DEFAULT,
	LastName            VARCHAR(30) COLLATE DATABASE_DEFAULT,
	IsCurrent           INT,
	IsActive            INT,
	Title               VARCHAR(20) COLLATE DATABASE_DEFAULT,
	HomeAddress1        VARCHAR(60) COLLATE DATABASE_DEFAULT,
	HomeAddress2        VARCHAR(60) COLLATE DATABASE_DEFAULT,
	HomeAddress3        VARCHAR(120) COLLATE DATABASE_DEFAULT,
	HomeCity            VARCHAR(60) COLLATE DATABASE_DEFAULT,
	HomePostcode        VARCHAR(10) COLLATE DATABASE_DEFAULT,
	HomeState           VARCHAR(60) COLLATE DATABASE_DEFAULT,
	HomeCountry         VARCHAR(5) COLLATE DATABASE_DEFAULT,
	Qualifications      VARCHAR(20) COLLATE DATABASE_DEFAULT,
	EmailAddress        VARCHAR(100) COLLATE DATABASE_DEFAULT,
	RoleDescription     NVARCHAR(100) COLLATE DATABASE_DEFAULT,
	GeneralNotes        VARCHAR(MAX) COLLATE DATABASE_DEFAULT,
	CategoryCode        VARCHAR(10) COLLATE DATABASE_DEFAULT,
	IsStudent           INT,
	SaludId             VARCHAR(15) COLLATE DATABASE_DEFAULT,
	RowNum              INT,
	DisabledUser        INT,
	FullName            VARCHAR(200) COLLATE DATABASE_DEFAULT,
	UserRecordNum       VARCHAR(25) COLLATE DATABASE_DEFAULT,
	ProviderRecordNum   VARCHAR(25) COLLATE DATABASE_DEFAULT
);

;WITH BaseUsers AS (
	SELECT 
		s.[STAFF_CODE]                  AS UserCode,
		s.[FORENAME1]                   AS FirstName,
		s.[SURNAME]                     AS LastName,
		s.[IS_CURRENT]                  AS IsCurrent,
		u.[IS_ACTIVE]                   AS IsActive,
		s.[TITLE],
		s.[HOME_ADDRESS1],
		s.[HOME_ADDRESS2],
		s.[HOME_ADDRESS3],
		s.[HOME_CITY],
		s.[HOME_POSTCODE],
		s.[HOME_STATE],
		s.[HOME_COUNTRY],
		s.[QUALIFICATIONS],
		s.[EMAIL],
		r.[DESCRIPTION]                 AS RoleDescription,
		s.[GENERAL_NOTES],
		sc.[CODE]                       AS CategoryCode,
		st.[IS_STUDENT],
		s.[STAFF_CODE]                  AS SaludId,
		ROW_NUMBER() OVER (ORDER BY u.[USERID]) AS RowNum
	FROM dbo.DHS_STAFF AS s
	LEFT JOIN dbo.DHSSYS_USERS AS u ON u.[USERID] = s.[STAFF_CODE]
	LEFT JOIN dbo.DHS_STAFF_TYPES AS st ON st.[TYPE] = s.[STAFF_TYPE]
	LEFT JOIN dbo.DHS_STAFF_CATEGORIES AS sc ON sc.[CODE] = st.[CATEGORY_CODE]
	LEFT JOIN dbo.DHS_STAFF_CLINIC_ROLES AS r ON r.[ROLE] = s.[CLINIC_ROLE]
	WHERE NOT EXISTS (SELECT 1 FROM dbo.WINLOGON AS w WHERE w.[name] COLLATE DATABASE_DEFAULT = s.[STAFF_CODE])
)
INSERT INTO #ComputedUsers (UserCode, FirstName, LastName, IsCurrent, IsActive, Title,
		HomeAddress1, HomeAddress2, HomeAddress3, HomeCity, HomePostcode,
		HomeState, HomeCountry, Qualifications, EmailAddress, RoleDescription,
		GeneralNotes, CategoryCode, IsStudent, SaludId, RowNum,
		DisabledUser, FullName, UserRecordNum, ProviderRecordNum)
	SELECT
		b.UserCode, b.FirstName, b.LastName, b.IsCurrent, b.IsActive, b.TITLE, b.HOME_ADDRESS1, b.HOME_ADDRESS2,
		LTRIM(RTRIM(b.HOME_ADDRESS3)), LTRIM(RTRIM(b.HOME_CITY)), b.HOME_POSTCODE, b.HOME_STATE, b.HOME_COUNTRY, b.QUALIFICATIONS, b.EMAIL,
		b.RoleDescription, b.GENERAL_NOTES, b.CategoryCode, b.IS_STUDENT, b.SaludId, b.RowNum,
		CASE WHEN b.IsActive = 0 OR b.IsCurrent IS NULL OR b.IsCurrent = 0 THEN 1 ELSE 0 END AS DisabledUser,
		LTRIM(RTRIM(ISNULL(b.FirstName,''))) 
			+ CASE WHEN LEN(ISNULL(b.FirstName,'')) > 0 AND LEN(ISNULL(b.LastName,'')) > 0 THEN ' ' ELSE '' END
			+ LTRIM(RTRIM(ISNULL(b.LastName,''))) AS FullName,
		RIGHT(REPLICATE('0',10) + CAST(b.RowNum + @nextUserRecordNum AS VARCHAR(10)), 10) 
			+ ':00005:' + RIGHT(REPLICATE('0',5) + CAST(@siteId AS VARCHAR(5)),5) AS UserRecordNum,
		RIGHT(REPLICATE('0',10) + CAST(b.RowNum + @nextProviderRecordNum AS VARCHAR(10)), 10) 
			+ ':00034:' + RIGHT(REPLICATE('0',5) + CAST(@siteId AS VARCHAR(5)),5) AS ProviderRecordNum
	FROM BaseUsers b

-- users
INSERT INTO dbo.WINLOGON ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [name],
		[userName], [firstName], [emailAddress], [NotifyMethod], [defaultClinic], [MigrationSourceId])
	SELECT c.UserRecordNum, @siteId, 0, @dateTimeNow, @dateTimeNow, c.UserCode, c.FullName, c.FirstName,	
		c.EmailAddress, 0, 'UDH', c.SaludId
	FROM #ComputedUsers c

-- user login
INSERT INTO dbo.UserLogin ([UserID], [Password], [PasswordSet], [ChangePassAtNextLogon],
		[UserCannotChangePassword], [PasswordNeverExpires], [AttemptCount], [Status], [MigrationSourceId])
	SELECT c.UserCode, @password, @dateTimeOffsetNow, 0, 0, 1, 0, c.DisabledUser, c.SaludId
	FROM #ComputedUsers c

-- provider category link
INSERT INTO dbo.ProviderCategoryLink ([ProviderCategory_Id], [ProviderCode], [MigrationSourceId])
	SELECT pc.[Id], c.UserCode, c.SaludId
	FROM #ComputedUsers c
	INNER JOIN dbo.ProviderCategory pc ON pc.[MigrationSourceId] = c.CategoryCode
	WHERE c.CategoryCode IS NOT NULL

-- configuration group membership
INSERT INTO dbo.ConfigurationGroupMembership ([DomainUser], [ConfigurationGroupId], [MigrationSourceId])
	SELECT c.UserCode, cg.Id, up.PROFILEID + c.UserCode COLLATE DATABASE_DEFAULT
	FROM #ComputedUsers c
	INNER JOIN dbo.DHSSYS_USERPROFILES AS up ON up.[USERID] = c.[UserCode] COLLATE DATABASE_DEFAULT
	INNER JOIN dbo.ConfigurationGroup AS cg ON UPPER(cg.[ConfigGroupName] COLLATE DATABASE_DEFAULT) = UPPER(up.[PROFILEID])
	WHERE NOT EXISTS
		(SELECT 1 FROM dbo.ConfigurationGroupMembership m WHERE m.[DomainUser] = c.UserCode AND m.[ConfigurationGroupId] = cg.[Id])

-- providers
INSERT INTO dbo.DENTIST4 ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [code],
		[name], [firstName], [profTitle], [EmailAddress], [wProviderType], [qualifications],
		[wProviderExternal], [AppointmentColour], [PlanColour], [addr1], [addr2], [addr3], [post],
		[ssNote], [bIsStudent], [DefaultAcademicRoleId], [MigrationSourceId])
	SELECT
		c.ProviderRecordNum, @siteId, CASE WHEN c.DisabledUser = 1 THEN 2 ELSE 0 END,
		@dateTimeNow, @dateTimeNow, c.UserCode, c.FullName, c.FirstName, c.TITLE, c.EmailAddress,
		0, c.Qualifications, 0, NULL, NULL, COALESCE(c.HomeAddress1 + ', ','') + COALESCE(c.HomeAddress2,''),
		CASE WHEN LEN(COALESCE(c.HomeAddress3 + ', ','') + COALESCE(c.HomeCity,'')) > 120
			THEN LEFT(COALESCE(c.HomeAddress3 + ', ','') + COALESCE(c.HomeCity,''), 117) + '...'
			ELSE COALESCE(c.HomeAddress3 + ', ','') + COALESCE(c.HomeCity,'') END,
		COALESCE(c.HomeState + ', ','') + COALESCE(c.HomeCountry,''), c.HomePostcode,
		CASE WHEN LEN(ISNULL(c.GeneralNotes,'')) > 200 THEN LEFT(c.GeneralNotes, 197) + '...' ELSE c.GeneralNotes END,
		CASE WHEN c.IsStudent = -1 THEN 1 ELSE 0 END, a.[Id], c.SaludId
	FROM #ComputedUsers c
	LEFT JOIN dbo.AcademicRole a ON a.[Description] = c.RoleDescription
	WHERE c.IsCurrent IS NOT NULL

DROP TABLE #ComputedUsers

SET @nextProviderRecordNum = (SELECT TOP 1 CAST(LEFT([RecordNum], 10) AS INT) + 1 FROM dbo.DENTIST4 ORDER BY [RecordNum] DESC)
UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextProviderRecordNum WHERE [FileName] = 'DENTIST4' AND [lSiteID] = @siteId

SET @nextUserRecordNum = (SELECT TOP 1 CAST(LEFT([RecordNum], 10) AS INT) + 1 FROM dbo.WINLOGON ORDER BY [RecordNum] DESC)
UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextUserRecordNum WHERE [FileName] = 'WINLOGON' AND [lSiteID] = @siteId

-- all users have access to all clinics
INSERT INTO dbo.UserClinic ([Clinic], [UserId])
	SELECT tClinic.[code], tUserLogin.[UserID]
	FROM dbo.UserLogin AS tUserLogin
	CROSS JOIN dbo.CLINIC AS tClinic
	WHERE tClinic.[deleted] = 0 AND tClinic.[MigrationSourceId] IS NOT NULL


SET @nextProviderRecordNum = (SELECT TOP 1 CAST(LEFT([RecordNum], 10) AS INT) + 1 FROM dbo.DENTIST4 ORDER BY [RecordNum] DESC)
UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextProviderRecordNum WHERE [FileName] = 'DENTIST4' AND [lSiteID] = @siteId


-- create a migration user that will be used whenever a user is required but is not known
IF NOT EXISTS (SELECT 1 FROM dbo.WINLOGON WHERE [name] = 'MIGRATION')
BEGIN
	SET @dateTimeNow = GETDATE()

	DECLARE @userRecordNum AS VARCHAR(25)
	EXECUTE dbo.spSpark_GetNextRecordNum 'WINLOGON', @userRecordNum OUTPUT
	INSERT INTO dbo.WINLOGON ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [name] /* code */,
			[userName] /* last name */, [firstName], [emailAddress], [NotifyMethod], [MigrationSourceId])
		VALUES (@userRecordNum, @siteId, 0, @dateTimeNow, @dateTimeNow, 'MIGRATION', '', '', '',
			0 /* internal messaging */, '')

	DECLARE @providerRecordNum AS VARCHAR(25)
	EXECUTE dbo.spSpark_GetNextRecordNum 'DENTIST4', @providerRecordNum OUTPUT
	INSERT INTO dbo.DENTIST4 ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [code], [name],
			[firstName], [profTitle], [EmailAddress], [wProviderType], [bIsStudent], [bFaculty], [bPostgradStudent],
			[qualifications], [wProviderExternal], [defaultPayorCode], [AppointmentColour], [PlanColour],
			[addr1], [addr2], [addr3], [post], [ssPracticumGroup], [ssNote], [MigrationSourceId])
		VALUES (@providerRecordNum, @siteId, 0, @dateTimeNow, @dateTimeNow, 'MIGRATION', '', '',
			'', '', 0, 0, 0, 0, '', 0, '', NULL, NULL, '', '', '', '', NULL, '', '')

	-- the migration user does not need to login, so does not need to be added to the UserLogin or UserClinic
	-- tables
END


-- link providers to provider roles
INSERT INTO dbo.ProviderRoleLink ([ProviderRoleId], [ProviderId], [MigrationSourceId])
	SELECT tProviderRole.[Id], sStaff.[STAFF_CODE], sStaff.[STAFF_CODE]
	FROM dbo.DHS_STAFF AS sStaff
	LEFT JOIN dbo.DHS_STAFF_TYPES AS sStaffTypes ON sStaffTypes.[TYPE] = sStaff.[STAFF_TYPE]
	LEFT JOIN dbo.ProviderRoles AS tProviderRole ON tProviderRole.[code] = sStaffTypes.[TYPE]
	LEFT JOIN dbo.DENTIST4 AS tProvider ON tProvider.[code] = sStaff.[STAFF_CODE]
	WHERE tProviderRole.[Id] IS NOT NULL AND tProvider.[code] IS NOT NULL


/*
-- representative data from this migration - run this before and after making any optimisations, outputting
-- 'results to file', then compare the before and after files to verify that the optimisation hasn't
-- introduced any changes to the data

SELECT [Code], [Description], [Type], [MigrationSourceId]
	FROM dbo.ProviderRoles
	ORDER BY [MigrationSourceId]

SELECT [Description], [ActiveStatus], [MigrationSourceId]
	FROM dbo.ProviderCategory
	ORDER BY [MigrationSourceId]

SELECT [Description], [AppliesToStudentClinicians], [AppliesToStaff], [MigrationSourceId]
	FROM dbo.AcademicRole
	WHERE [MigrationSourceId] IS NOT NULL
	ORDER BY [MigrationSourceId]

SELECT [ProviderCode], pc.[Description], pcl.[MigrationSourceId]
	FROM dbo.ProviderCategoryLink AS pcl
	INNER JOIN dbo.ProviderCategory AS pc ON pc.[Id] = pcl.[ProviderCategory_Id]
	ORDER BY pcl.[MigrationSourceId]

SELECT [UserID], [Password], [Status], [MigrationSourceId]
	FROM dbo.UserLogin 
	ORDER BY [MigrationSourceId]

SELECT [name], [userName], [firstName], [emailAddress], [NotifyMethod], [defaultClinic], [MigrationSourceId]
	FROM dbo.WINLOGON
	ORDER BY [MigrationSourceId]

SELECT [code], [name], [firstName], [profTitle], [EmailAddress], [wProviderType], [qualifications],
		[wProviderExternal], [AppointmentColour], [PlanColour], [addr1], [addr2], [addr3], [post], [ssNote],
		[bIsStudent], ar.[Description], d4.[MigrationSourceId]
	FROM dbo.DENTIST4 AS d4
	LEFT JOIN dbo.AcademicRole AS ar ON [DefaultAcademicRoleId] = ar.[Id]
	ORDER BY d4.[MigrationSourceId]

SELECT [DomainUser], cg.[ConfigGroupName], cgm.[MigrationSourceId]
	FROM dbo.ConfigurationGroupMembership AS cgm
	INNER JOIN dbo.ConfigurationGroup AS cg ON cgm.[ConfigurationGroupId] = cg.[Id]
	ORDER BY cgm.[MigrationSourceId]

-- run the following scripts to verify that no duplicate record numbers have been issued for
-- user and provider tables
WITH duplicates AS
	(SELECT [RecordNum] FROM dbo.WINLOGON GROUP BY [RecordNum] HAVING COUNT(*) > 1)
SELECT table1.* FROM dbo.WINLOGON AS table1
INNER JOIN duplicates AS table2 ON table1.[RecordNum] = table2.[RecordNum]

WITH duplicates AS
	(SELECT [RecordNum] FROM dbo.DENTIST4 GROUP BY [RecordNum] HAVING COUNT(*) > 1)
SELECT table1.* FROM dbo.DENTIST4 AS table1
INNER JOIN duplicates AS table2 ON table1.[RecordNum] = table2.[RecordNum]

*/
