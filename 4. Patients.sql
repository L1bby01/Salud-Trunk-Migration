-- Patients


IF COL_LENGTH('dbo.DCONTACT', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DCONTACT ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.DCONTACT WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PatientDemographicHistory', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PatientDemographicHistory ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientDemographicHistory WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.DEBTOR4', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DEBTOR4 ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.DEBTOR4 WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PersonLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PersonLink ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PersonLink WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.DEBTTYPE', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DEBTTYPE ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.DEBTTYPE WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.DEBTTYPE2', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DEBTTYPE2 ADD [MigrationSourceId] VARCHAR(5) DEFAULT NULL END
GO
DELETE FROM dbo.DEBTTYPE2 WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.InactiveTypes', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.InactiveTypes ADD [MigrationSourceId] VARCHAR(1) DEFAULT NULL END
GO
DELETE FROM dbo.InactiveTypes WHERE [MigrationSourceId] IS NOT NULL
GO

DECLARE @FrenchTitleAbbreviations TABLE (Abbreviation varchar(5), TitleDescription nvarchar(500))

DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ()
UPDATE dbo.FILEINFO SET [NextRecordNum] = 0
	WHERE [FileName] = 'DEBTOR4' AND [lSiteID] = @siteId
UPDATE dbo.FILEINFO SET [NextRecordNum] = 0
	WHERE [FileName] = 'DCONTACT' AND [lSiteID] = @siteId

DECLARE @nextDebtorRecordNumber AS INT = 0, @nextDebtorContactRecordNumber AS INT = 0

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @malePronounIds TABLE ([Id] UNIQUEIDENTIFIER)
DECLARE @femalePronounIds TABLE ([Id] UNIQUEIDENTIFIER)
DECLARE @malePronounId AS UNIQUEIDENTIFIER 
DECLARE @femalePronounId AS UNIQUEIDENTIFIER 
                               
DECLARE @DefaultLanguage nvarchar(64) =
	(select l.Description
		from ConfigurationData cd 
		join Configuration c on c.Id = cd.ConfigId and c.ConfigurationKey = 'Configuration.System.Localisation.Default Language'
		join Language l on l.Id = cd.ConfigValue)

if @DefaultLanguage = 'English'
begin
-- get the ids of the male and female gender pronoun records, creating them if necessary
INSERT INTO @malePronounIds (Id) SELECT [Id] FROM dbo.GenderPronoun WHERE [SubjectivePronoun] = 'He' AND [Deleted] = 0
IF (SELECT COUNT(1) FROM @malePronounIds) = 0
	INSERT INTO dbo.GenderPronoun ([Description], [SubjectivePronoun], [ObjectivePronoun], [IndependentPossessivePronoun], [DependentPossessivePronoun], [ReflexivePronoun], [Id])
		OUTPUT INSERTED.[Id] INTO @malePronounIds
		VALUES ('He/Him', 'He', 'Him', 'His', 'His', 'Himself', NEWID())
SET @malePronounId = (SELECT TOP 1 [Id] FROM @malePronounIds)

INSERT INTO @femalePronounIds (Id) SELECT [Id] FROM dbo.GenderPronoun WHERE [SubjectivePronoun] = 'She' AND [Deleted] = 0
IF (SELECT COUNT(1) FROM @femalePronounIds) = 0
	INSERT INTO dbo.GenderPronoun ([Description], [SubjectivePronoun], [ObjectivePronoun], [IndependentPossessivePronoun], [DependentPossessivePronoun], [ReflexivePronoun], [Id])
		OUTPUT INSERTED.[Id] INTO @femalePronounIds
		VALUES ('She/Her', 'She', 'Her', 'Hers', 'Hers', 'Herself', NEWID())
SET @femalePronounId = (SELECT TOP 1 [Id] FROM @femalePronounIds)

-- create the male and female genders if necessary
IF NOT EXISTS (SELECT 1 FROM dbo.Gender WHERE [Description] = 'Male' AND [Deleted] = 0)
	INSERT INTO dbo.Gender ([Description], [Code], [DefaultGenderPronounId], [DICOMCode], [FHIRCode], [GenderMaleFemaleNeutral])
		VALUES ('Male', 1, @malePronounId, 'M', 'male', 1 /* eGenderMaleFemaleNeutral.Male */)

IF NOT EXISTS (SELECT 1 FROM dbo.Gender WHERE [Description] = 'Female' AND [Deleted] = 0)
	INSERT INTO dbo.Gender ([Description], [Code], [DefaultGenderPronounId], [DICOMCode], [FHIRCode], [GenderMaleFemaleNeutral])
		VALUES ('Female', 2, @femalePronounId, 'F', 'female', 0 /* eGenderMaleFemaleNeutral.Female */)

end
if @DefaultLanguage = 'Francais'
BEGIN
-- Check for Gender Pronouns
INSERT INTO @malePronounIds (Id) SELECT [Id] FROM dbo.GenderPronoun WHERE [SubjectivePronoun] = 'Il' AND [Deleted] = 0
IF (SELECT COUNT(1) FROM @malePronounIds) = 0
	INSERT INTO dbo.GenderPronoun ([Description], [SubjectivePronoun], [ObjectivePronoun], [IndependentPossessivePronoun], [DependentPossessivePronoun], [ReflexivePronoun], [Id])
		OUTPUT INSERTED.[Id] INTO @malePronounIds
		VALUES ('Il/Lui', 'Il', 'Lui', 'Son', 'Son', 'Lui-même', NEWID())
SET @malePronounId = (SELECT TOP 1 [Id] FROM @malePronounIds)
INSERT INTO @femalePronounIds (Id) SELECT [Id] FROM dbo.GenderPronoun WHERE [SubjectivePronoun] = 'Elle' AND [Deleted] = 0
IF (SELECT COUNT(1) FROM @femalePronounIds) = 0
	INSERT INTO dbo.GenderPronoun ([Description], [SubjectivePronoun], [ObjectivePronoun], [IndependentPossessivePronoun], [DependentPossessivePronoun], [ReflexivePronoun], [Id])
		OUTPUT INSERTED.[Id] INTO @femalePronounIds
		VALUES ('Elle', 'Elle', 'Elle', 'Sa', 'Sa', 'Elle-même', NEWID())
SET @femalePronounId  = (SELECT TOP 1 [Id] FROM @femalePronounIds)

-- Migrate the gender descriptions from DHS_PAT_GENDER 
update g set Description = REPLACE(REPLACE(pg.DESCRIPTION,'HOMME','Homme'),'FEMME','Femme'),
			 DefaultGenderPronounId = case when pg.CODE = 'M' then @malePronounId
									  when pg.CODE = 'F' then @femalePronounId end
from Gender g
join DHS_PAT_GENDER pg on pg.CODE = g.DICOMCode

INSERT INTO @FrenchTitleAbbreviations (Abbreviation, TitleDescription)
SELECT 
CODE,
case when nt.CODE IN ('M','M.') THEN 'Monsieur'
		when nt.CODE = 'mme' THEN 'Madame'
		when nt.CODE = 'mlle' THEN 'Mademoiselle'
		when nt.CODE = 'dr' THEN 'Docteur' end
FROM DHS_NAME_TITLES nt

END

-- type 1
IF (SELECT COUNT(1) FROM dbo.DEBTTYPE) = 0
BEGIN
	INSERT INTO dbo.DEBTTYPE ([RecordNum], [Deleted], [SiteId], [CreatedDate], [CreatedTime], [type], [description],
			[MigrationSourceId])
		SELECT REPLICATE('0', 10 - LEN(CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(10))))
				+ CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS VARCHAR(10)) + ':00039:'
				+ REPLICATE('0', 5 - LEN(CAST(@siteId AS VARCHAR(5)))) + CAST(@siteId AS VARCHAR(5)) AS [Recordnum],
			0, @siteId, GETDATE(), GETDATE(), [CODE], [DESCRIPTION], [CODE]
		FROM dbo.DHS_PX_FINANCIAL_CLASS

	DECLARE @countType1 AS INT = (SELECT COUNT(1) FROM dbo.DEBTTYPE)
	UPDATE dbo.FILEINFO SET [NextRecordNum] = @countType1 WHERE [FileName] = 'DEBTTYPE' AND [lSiteID] = @siteId
END

-- inactive reasons
INSERT INTO dbo.InactiveTypes ([Description], [IsCancelAppt], [IsCancelRecall], [IsNoApptBooking], [IsNoRecalls], [IsNoTrtPlanning],
		[IsPurgeExistingReferrals], [InactivateAssignments], [IsDisallowLaboratoryRequests], [DisallowAddingToWaitlist], 
		[DisallowReferralEntry], [IsDoNotPrintStatement], [SetPatientStatusToDischarged], [SetWaitingAndActiveWaitlistEntriesToStatus],
		[UpdatedWaitlistStatus], [SetDeceased], [MigrationSourceId])
	SELECT [REASON_DESC], 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 3 /* WaitlistStatus.Purged */,
		CASE WHEN [REASON_CODE] = 'D' THEN 1 ELSE 0 END, [REASON_CODE]
	FROM dbo.DHS_PAT_DISCHARGE_REASON dr
	LEFT JOIN InactiveTypes it on dr.REASON_DESC = it.Description
	where it.Id is null

DECLARE @otherInactiveType AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.InactiveTypes WHERE [Description] = 'Autre')
	
	
-- patients
DECLARE @unregisteredRegistrationLevelId AS UNIQUEIDENTIFIER =
    (SELECT TOP 1 [Id] FROM dbo.RegistrationLevel WHERE [ApplicationLevel] = 2 /* eRegistrationLevel.Unregistered */ AND [Deleted] = 0)

IF OBJECT_ID('tempdb..#ToInsert') IS NOT NULL DROP TABLE #ToInsert
IF OBJECT_ID('tempdb..#EmailSeq') IS NOT NULL DROP TABLE #EmailSeq
IF OBJECT_ID('tempdb..#KinCandidates') IS NOT NULL DROP TABLE #KinCandidates
IF OBJECT_ID('tempdb..#KinInsertPrep') IS NOT NULL DROP TABLE #KinInsertPrep

-- create a table that maps the Salud Enterprise registration levels to the descriptions of Titanium's registration levels
CREATE TABLE #RegistrationLevelMapping
(
    RegLevel VARCHAR(5) NOT NULL,
	PatientType1 VARCHAR(5) NOT NULL,
    RegistrationLevel NVARCHAR(256)  NOT NULL
)

INSERT INTO #RegistrationLevelMapping
	VALUES	('ENRG',	'ENREG',	N'Patient régulier'),
			('INSC',	'ENREG',	N'Patient régulier'),
			('LIMIT',	'LIMIT',	N'Patient limité'),
			('PAP',		'ENREG',	N'Patient régulier'),
			('PRIVE',	'PRIVE',	N'Pratique privée'),
			('RCSD1',	'ENREG',	N'Patient régulier'),
			('RCSD4',	'ENREG',	N'Patient régulier'),
			('RCSD6',	'ENREG',	N'Patient régulier'),
			('RXDX',	'ENREG',	N'Patient régulier')

;WITH SourcePatients AS (
    SELECT
        sPatient.[HOSPITAL_NO]                    AS Number,
        COALESCE(t.Description, '')				  AS Title,
        sPatient.[FORENAME1]                      AS FirstName,
        sPatient.[SURNAME]                        AS LastName,
        sPatient.[MAIDEN_SURNAME]                 AS OtherName,
        NULLIF(sPatient.[HOME_ADDRESS1], '')      AS Address1,
        NULLIF(sPatient.[HOME_ADDRESS2], '')      AS Address2,
        NULLIF(sPatient.[HOME_ADDRESS3], '')      AS Address3,
        al.Area1								  AS City,
		cs.Code					      AS [State],
		c.ISOCode						  AS Country,
        sPatient.[HOME_POSTCODE]                  AS PostCode,
        LTRIM(RTRIM(ISNULL(sPatient.[AREA_CODE1], '') + ' ' + ISNULL(sPatient.[TELEPHONE1], ''))) AS Phone1,
        LTRIM(RTRIM(ISNULL(sPatient.[AREA_CODE2], '') + ' ' + ISNULL(sPatient.[TELEPHONE2], ''))) AS Phone2,
        LTRIM(RTRIM(ISNULL(sPatient.[AREA_CODEFAX], '') + ' ' + ISNULL(sPatient.[FAX], '')))      AS Phone3,
        LTRIM(RTRIM(ISNULL(sPatient.[AREA_CODE4], '') + ' ' + ISNULL(sPatient.[TELEPHONE4], ''))) AS Phone4,
        ISNULL((SELECT [DESCRIPTION] FROM dbo.DHS_PAT_PHONE_LOCATION WHERE [CODE] = sPatient.[PHONE_LOCATION1] AND sPatient.[TELEPHONE1] IS NOT NULL), '') AS PhoneLoc1,
        ISNULL((SELECT [DESCRIPTION] FROM dbo.DHS_PAT_PHONE_LOCATION WHERE [CODE] = sPatient.[PHONE_LOCATION2] AND sPatient.[TELEPHONE2] IS NOT NULL), '') AS PhoneLoc2,
        ISNULL((SELECT [DESCRIPTION] FROM dbo.DHS_PAT_PHONE_LOCATION WHERE [CODE] = sPatient.[PHONE_LOCATION3] AND sPatient.[FAX] IS NOT NULL), '')        AS PhoneLoc3,
        ISNULL(sPatient.[PHONE_CONTACT_NAME], '') AS PhoneLoc4,
        sPatient.[EMAIL]                          AS Email,
        TRY_CAST(sPatient.[BIRTH_DATE] AS DATETIME) AS BirthDate,
        sPatient.[ETHNIC_ORIGIN]                  AS Race,
        sPatient.[REGISTRATION_DATE]              AS RegistrationDate,
        tGender.[Id]                              AS GenderId,
        tGender.[DefaultGenderPronounId]          AS GenderPronounId,
        sPatient.[REG_LEVEL]                      AS RegLevel,
        sPatient.[KIN_TITLE]                      AS KinTitle,
        sPatient.[KIN_FORENAME1]                  AS KinFirstName,
        sPatient.[KIN_SURNAME]                    AS KinLastName,
        sPatient.[KIN_TELEPHONE]                  AS KinPhone,
        sRelationship.[Description]               AS KinRelationship,
        sPatient.[KIN_POSTCODE]                   AS KinPostcode,
        sPatient.[KIN_CITY]                       AS KinCity,
        sPatient.[KIN_STATE]                      AS KinState,
        sPatient.[KIN_COUNTRY]                    AS KinCountry,
		sPatient.[DISCHARGED]                     AS Discharged,
		sPatient.[STATUS_TYPE]					  AS StatusType
    FROM dbo.DHS_PATIENT_INFO AS sPatient
    LEFT JOIN dbo.DHS_BM_PX_RELATIONSHIP AS sRelationship ON sPatient.[KIN_PAT_RELATIONSHIP] = sRelationship.[CODE]
	LEFT JOIN dbo.DHS_PAT_GENDER g on g.CODE = sPatient.[SEX]
    LEFT JOIN dbo.Gender AS tGender ON tGender.[Description] COLLATE DATABASE_DEFAULT = Coalesce(g.[DESCRIPTION], 'Unstated')
	LEFT JOIN DHS_NAME_TITLES nt ON sPatient.TITLE = nt.CODE
	LEFT JOIN @FrenchTitleAbbreviations ft on ft.Abbreviation = nt.CODE
	LEFT JOIN Title t on t.Description = coalesce(ft.TitleDescription,sPatient.TITLE)
	LEFT JOIN dbo.AddressLookup al on sPatient.HOME_CITY collate French_CI_AI = al.Area1  collate French_CI_AI
	LEFT JOIN dbo.CountryStates cs on sPatient.[HOME_STATE] collate French_CI_AI = cs.[Description]  collate French_CI_AI
	LEFT JOIN dbo.DHS_COUNTRY_CODES AS sCountry ON sCountry.[CODE] = sPatient.[HOME_COUNTRY]
	LEFT JOIN Country c on c.Description = sCountry.NAME
),
PhoneUnpivot AS (
    SELECT sp.Number,
           v.PhSeq,
           NULLIF(LTRIM(RTRIM(v.PhValue)), '') AS PhValue,
           CASE WHEN LTRIM(RTRIM(ISNULL(v.LocationDesc, ''))) = '' THEN NULL ELSE LTRIM(RTRIM(v.LocationDesc)) END AS PhLoc
    FROM SourcePatients sp
    CROSS APPLY ( VALUES
        (1, sp.Phone1, sp.PhoneLoc1),
        (2, sp.Phone2, sp.PhoneLoc2),
        (3, sp.Phone3, sp.PhoneLoc3)
    ) v(PhSeq, PhValue, LocationDesc)
    WHERE LTRIM(RTRIM(ISNULL(v.PhValue, ''))) <> ''
),
PhoneStats AS (
    SELECT
        sp.Number,
        MAX(CASE WHEN pu.PhSeq = 1 THEN pu.PhValue END) AS RawPhone1,
        MAX(CASE WHEN pu.PhSeq = 2 THEN pu.PhValue END) AS RawPhone2,
        MAX(CASE WHEN pu.PhSeq = 3 THEN pu.PhValue END) AS RawPhone3,
        MAX(CASE WHEN pu.PhSeq = 1 THEN pu.PhLoc END)   AS RawLoc1,	-- This line (and the two lines below) produce a warning:
        MAX(CASE WHEN pu.PhSeq = 2 THEN pu.PhLoc END)   AS RawLoc2, -- 'Null value is eliminated by an aggregate or other SET
        MAX(CASE WHEN pu.PhSeq = 3 THEN pu.PhLoc END)   AS RawLoc3, --  operation', but this is ok
        COUNT(pu.PhValue) AS NonNullPhoneCount,
        SUM(CASE WHEN pu.PhLoc IN ('Home','Work','Mobile') THEN 1 ELSE 0 END) AS NumLocsInStandardSet,
        COUNT(DISTINCT pu.PhLoc) AS DistinctLocCount
    FROM SourcePatients sp
    LEFT JOIN PhoneUnpivot pu ON pu.Number = sp.Number
    GROUP BY sp.Number
),
P1 AS (
    SELECT
        sp.Number,
        CASE WHEN ISNULL(ps.RawPhone1,'') = '' THEN NULL ELSE ps.RawPhone1 END AS p1_val,
        CASE WHEN ISNULL(ps.RawLoc1,'') = '' THEN NULL ELSE ps.RawLoc1 END AS p1_loc,
        CASE
            WHEN ISNULL(ps.RawPhone1,'') = '' THEN NULL
            WHEN ps.RawLoc1 = 'Home' THEN 'Home'
            WHEN ps.RawLoc1 = 'Work' THEN 'Work'
            WHEN ps.RawLoc1 = 'Mobile' THEN 'Mobile'
            WHEN ISNULL(ps.RawLoc2,'') <> 'Home' AND ISNULL(ps.RawLoc3,'') <> 'Home' THEN 'Home'
            WHEN ISNULL(ps.RawLoc2,'') <> 'Work' AND ISNULL(ps.RawLoc3,'') <> 'Work' THEN 'Work'
            WHEN ISNULL(ps.RawLoc2,'') <> 'Mobile' AND ISNULL(ps.RawLoc3,'') <> 'Mobile' THEN 'Mobile'
            ELSE NULL
        END AS p1_slot
    FROM SourcePatients sp
    LEFT JOIN PhoneStats ps ON ps.Number = sp.Number
),
P2 AS (
    SELECT
        p1.Number,
        p1.p1_val,
        p1.p1_slot,
        ps.RawPhone2 AS p2_val,
        CASE
            WHEN ISNULL(ps.RawPhone2,'') = '' THEN NULL
            WHEN ps.RawLoc2 = 'Home' AND (p1.p1_slot IS NULL OR p1.p1_slot <> 'Home') THEN 'Home'
            WHEN ps.RawLoc2 = 'Work' AND (p1.p1_slot IS NULL OR p1.p1_slot <> 'Work') THEN 'Work'
            WHEN ps.RawLoc2 = 'Mobile' AND (p1.p1_slot IS NULL OR p1.p1_slot <> 'Mobile') THEN 'Mobile'
            WHEN (p1.p1_slot IS NULL OR p1.p1_slot <> 'Home') AND ISNULL(ps.RawLoc3,'') <> 'Home' THEN 'Home'
            WHEN (p1.p1_slot IS NULL OR p1.p1_slot <> 'Work') AND ISNULL(ps.RawLoc3,'') <> 'Work' THEN 'Work'
            WHEN (p1.p1_slot IS NULL OR p1.p1_slot <> 'Mobile') AND ISNULL(ps.RawLoc3,'') <> 'Mobile' THEN 'Mobile'
            ELSE NULL
        END AS p2_slot
    FROM P1 p1
    LEFT JOIN PhoneStats ps ON ps.Number = p1.Number
),
P3 AS (
    SELECT
        p2.Number,
        p2.p1_val,
        p2.p1_slot,
        p2.p2_val,
        p2.p2_slot,
        ps.RawPhone3 AS p3_val,
        CASE
            WHEN ISNULL(ps.RawPhone3,'') = '' THEN NULL
            WHEN ps.RawLoc3 = 'Home' AND (p2.p1_slot IS NULL OR p2.p1_slot <> 'Home') AND (p2.p2_slot IS NULL OR p2.p2_slot <> 'Home') THEN 'Home'
            WHEN ps.RawLoc3 = 'Work' AND (p2.p1_slot IS NULL OR p2.p1_slot <> 'Work') AND (p2.p2_slot IS NULL OR p2.p2_slot <> 'Work') THEN 'Work'
            WHEN ps.RawLoc3 = 'Mobile' AND (p2.p1_slot IS NULL OR p2.p1_slot <> 'Mobile') AND (p2.p2_slot IS NULL OR p2.p2_slot <> 'Mobile') THEN 'Mobile'
            WHEN (p2.p1_slot IS NULL OR p2.p1_slot <> 'Home') AND (p2.p2_slot IS NULL OR p2.p2_slot <> 'Home') THEN 'Home'
            WHEN (p2.p1_slot IS NULL OR p2.p1_slot <> 'Work') AND (p2.p2_slot IS NULL OR p2.p2_slot <> 'Work') THEN 'Work'
            WHEN (p2.p1_slot IS NULL OR p2.p1_slot <> 'Mobile') AND (p2.p2_slot IS NULL OR p2.p2_slot <> 'Mobile') THEN 'Mobile'
            ELSE NULL
        END AS p3_slot
    FROM P2 p2
    LEFT JOIN PhoneStats ps ON ps.Number = p2.Number
),
FinalPhoneMapping AS (
    SELECT
        p.Number,
        CASE
            WHEN p.p1_slot = 'Home' THEN p.p1_val
            WHEN p.p2_slot = 'Home' THEN p.p2_val
            WHEN p.p3_slot = 'Home' THEN p.p3_val
            ELSE NULL
        END AS HomePhone,
        CASE
            WHEN p.p1_slot = 'Work' THEN p.p1_val
            WHEN p.p2_slot = 'Work' THEN p.p2_val
            WHEN p.p3_slot = 'Work' THEN p.p3_val
            ELSE NULL
        END AS WorkPhone,
        CASE
            WHEN p.p1_slot = 'Mobile' THEN p.p1_val
            WHEN p.p2_slot = 'Mobile' THEN p.p2_val
            WHEN p.p3_slot = 'Mobile' THEN p.p3_val
            ELSE NULL
        END AS MobilePhone
    FROM (
        SELECT
            COALESCE(p1.Number, p2.Number, p3.Number) AS Number,
            p1.p1_val, p1.p1_slot,
            p2.p2_val, p2.p2_slot,
            p3.p3_val, p3.p3_slot
        FROM P1 p1
        FULL OUTER JOIN P2 p2 ON p1.Number = p2.Number
        FULL OUTER JOIN P3 p3 ON COALESCE(p1.Number, p2.Number) = p3.Number
    ) p
),
WithPhoneAndDischarge AS (
    SELECT
        sp.*,
        fp.HomePhone,
        fp.WorkPhone,
        fp.MobilePhone,
        NULLIF(LTRIM(RTRIM(sp.Phone3)), '') AS RawPhone3,
        NULLIF(LTRIM(RTRIM(sp.Phone4)), '') AS OtherPhone,
        NULLIF(LTRIM(RTRIM(sp.PhoneLoc4)), '') AS OtherPhoneNote,
        d.DISCHARGE_DATE,
        d.DISCHARGE_REASON,
        tInactiveTypes.[Id] AS InactiveReasonId,
		rlm.[PatientType1] AS Type1,
		tRegistrationLevel.[Id] AS RegLevelId
    FROM SourcePatients sp
    LEFT JOIN FinalPhoneMapping fp ON fp.Number = sp.Number
    OUTER APPLY (
        SELECT TOP 1 DISCHARGE_DATE, DISCHARGE_REASON
        FROM dbo.DHS_PATIENT_DISCHARGE d
        WHERE d.HOSPITAL_NO = sp.Number AND sp.[Discharged] = -1
        ORDER BY d.DISCHARGE_ID DESC
    ) d
    LEFT JOIN dbo.InactiveTypes tInactiveTypes ON tInactiveTypes.[MigrationSourceId] COLLATE DATABASE_DEFAULT = d.[DISCHARGE_REASON]
	LEFT JOIN #RegistrationLevelMapping rlm ON rlm.[RegLevel] COLLATE DATABASE_DEFAULT = sp.[RegLevel]
	LEFT JOIN dbo.RegistrationLevel tRegistrationLevel ON tRegistrationLevel.[Description] COLLATE DATABASE_DEFAULT = rlm.[RegistrationLevel]
)
SELECT
    wpd.Number,
    ROW_NUMBER() OVER (ORDER BY wpd.Number) AS rn,
    wpd.Title,
    wpd.FirstName,
    wpd.LastName,
    wpd.OtherName,
    wpd.Address1,
    wpd.Address2,
    wpd.Address3,
    wpd.City,
	wpd.State,
	wpd.Country,
    wpd.PostCode,
    wpd.HomePhone,
    wpd.WorkPhone,
    wpd.MobilePhone,
    wpd.OtherPhone,
    wpd.OtherPhoneNote,
    wpd.RawPhone3,
    wpd.Email,
    wpd.BirthDate,
    wpd.Race,
    wpd.RegistrationDate,
    wpd.GenderId,
    wpd.GenderPronounId,
	wpd.Type1,
    wpd.RegLevel,
	wpd.RegLevelId,
    wpd.DISCHARGE_DATE,
    wpd.InactiveReasonId,
    wpd.KinTitle,
    wpd.KinFirstName,
    wpd.KinLastName,
    wpd.KinPhone,
    wpd.KinRelationship,
    wpd.KinPostcode,
    wpd.KinCity,
    wpd.KinState,
    wpd.KinCountry,
	wpd.StatusType
INTO #ToInsert
FROM WithPhoneAndDischarge wpd

INSERT INTO dbo.DEBTOR4 ([RecordNum], [SiteID], [CreatedDate], [CreatedTime], [code], [title], [firstName],
    [lastName], [address1], [street2], [address2], [address3], [address4], [postCode1], [countryOfResidency],
	[homePhone], [phoneFax], [workPhone], [workPhContact], [phoneOther], [email], [dtBirth], [race], [dtEntry],
	[EntryDate], [wAboriginality], [eligibilityCat], [bPaperRecordExists], [GenderId], [GenderPronounId],
	[type1], [type2], [RegistrationLevelId], [dtInactive], [InactiveReason_Id], [wInactive], [MigrationSourceId])
	SELECT
		RIGHT(REPLICATE('0', 10) + CAST((@nextDebtorRecordNumber) + t.rn - 1 AS NVARCHAR(30)), 10)
			+ ':00019:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(30)), 5) AS RecordNum,
		@siteId,
		GETDATE(), GETDATE(),
		t.Number, t.Title, t.FirstName, t.LastName,
		t.Address1, t.Address2, t.Address3, t.City, t.[State],
		t.PostCode, t.Country, 
		LTRIM(RTRIM(ISNULL(t.HomePhone, ''))),
		LTRIM(RTRIM(ISNULL(t.WorkPhone, ''))),
		LTRIM(RTRIM(ISNULL(t.OtherPhone, ''))),
		CASE WHEN LEN(LTRIM(RTRIM(ISNULL(t.OtherPhoneNote, '')))) > 128 THEN LEFT(LTRIM(RTRIM(ISNULL(t.OtherPhoneNote, ''))), 125) + '...'
			ELSE LTRIM(RTRIM(ISNULL(t.OtherPhoneNote, ''))) END,
		LTRIM(RTRIM(ISNULL(t.MobilePhone, ''))),
		LTRIM(RTRIM(ISNULL(t.Email, ''))),
		t.BirthDate,
		t.Race,
		t.RegistrationDate,
		Tzdb.ConvertZone(t.RegistrationDate, @timezone, @timezone, 1, 1),
		7, -- wAboriginality constant
		'SALUD',
		1, -- bPaperRecordExists
		t.GenderId,
		t.GenderPronounId,
		t.Type1,
		NULL,
		t.RegLevelId,
		CASE
			WHEN t.StatusType <> 'F' THEN COALESCE(t.DISCHARGE_DATE, GETDATE())
			ELSE NULL
		END,
		CASE
			WHEN t.StatusType <> 'F' AND t.InactiveReasonId IS NOT NULL THEN t.InactiveReasonId
			WHEN t.StatusType <> 'F' AND t.InactiveReasonId IS NULL THEN @otherInactiveType
			ELSE NULL -- status 'F' or any other status is considered to be active
		END,
		CASE
			WHEN t.StatusType <> 'F' THEN 1
			ELSE 0
		END,
		t.Number
	FROM #ToInsert t
	OPTION (MAXDOP 1)

-- Compute inserted counts
DECLARE @InsertedPatientCount INT = (SELECT COUNT(1) FROM #ToInsert)
IF @InsertedPatientCount IS NULL SET @InsertedPatientCount = 0

DECLARE @dateTimeOffsetNow AS DATETIMEOFFSET(7) = Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1)
INSERT INTO dbo.PatientDemographicHistory ([PatientId], [PropertyName], [Value], [UserId], [Changed], [MigrationSourceId])
	SELECT
		RIGHT(REPLICATE('0', 10) + CAST((@nextDebtorRecordNumber) + t.rn - 1 AS NVARCHAR(30)), 10)
			+ ':00019:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(30)), 5) AS PatientRecordNum,
		'Maiden Name (Family Name)',
		t.OtherName,
		'MIGRATION',
		@dateTimeOffsetNow,
		t.Number
	FROM #ToInsert t
	WHERE LTRIM(RTRIM(ISNULL(t.OtherName, ''))) <> ''

IF OBJECT_ID('tempdb..#EmailSeq') IS NOT NULL DROP TABLE #EmailSeq

SELECT Number, rn, Email, ROW_NUMBER() OVER (ORDER BY Number) AS EmailSeq
	INTO #EmailSeq
	FROM #ToInsert
	WHERE LTRIM(RTRIM(ISNULL(Email, ''))) <> '';

INSERT INTO dbo.DCONTACT ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [ridPatient], [wType],
		[contact], [wAddressType], [bUseForSending], [MigrationSourceId])
	SELECT
		RIGHT(REPLICATE('0', 10) + CAST((@nextDebtorContactRecordNumber) + e.EmailSeq - 1 AS NVARCHAR(30)), 10)
			+ ':00237:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(30)), 5) AS ContactRecordNum,
		@siteId,
		0,
		GETDATE(), GETDATE(),
		RIGHT(REPLICATE('0', 10) + CAST((@nextDebtorRecordNumber) + e.rn - 1 AS NVARCHAR(30)), 10)
			+ ':00019:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(30)), 5) AS PatientRecordNum,
		1, -- email type
		e.Email,
		0,
		1,
		e.Number
	FROM #EmailSeq e;

DECLARE @InsertedContactCount INT = (SELECT COUNT(1) FROM #EmailSeq)
IF @InsertedContactCount IS NULL SET @InsertedContactCount = 0

IF OBJECT_ID('tempdb..#EmailSeq') IS NOT NULL DROP TABLE #EmailSeq

IF OBJECT_ID('tempdb..#KinCandidates') IS NOT NULL DROP TABLE #KinCandidates

SELECT
		t.Number AS PatientNumber,
		t.rn,
		t.KinTitle,
		t.KinFirstName,
		t.KinLastName,
		t.KinPhone,
		t.KinRelationship,
		t.KinPostcode,
		t.KinCity,
		t.KinState,
		t.KinCountry,
		ROW_NUMBER() OVER (ORDER BY t.Number) AS KinSeq
	INTO #KinCandidates
	FROM #ToInsert t
	WHERE LTRIM(RTRIM(ISNULL(t.KinFirstName, ''))) <> '' OR LTRIM(RTRIM(ISNULL(t.KinLastName, ''))) <> ''

IF OBJECT_ID('tempdb..#KinInsertPrep') IS NOT NULL DROP TABLE #KinInsertPrep

SELECT
		kc.*,
		RIGHT(REPLICATE('0', 10) + CAST((@nextDebtorRecordNumber + @InsertedPatientCount) + kc.KinSeq - 1 AS NVARCHAR(30)), 10)
			+ ':00019:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(30)), 5) AS KinRecordNum,
		RIGHT(REPLICATE('0', 10) + CAST((@nextDebtorRecordNumber) + kc.rn - 1 AS NVARCHAR(30)), 10)
			+ ':00019:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(30)), 5) AS PatientRecordNum
	INTO #KinInsertPrep
	FROM #KinCandidates kc

INSERT INTO dbo.DEBTOR4 ([RecordNum], [SiteID], [CreatedDate], [CreatedTime], [title], [firstName], [lastName],
		[RegistrationLevelId], [homePhone], [postCode1], [address3], [address4], [countryOfResidency],
		[unregistered], [MigrationSourceId])
	SELECT
		kip.KinRecordNum,
		@siteId,
		GETDATE(),
		GETDATE(),
		kip.KinTitle,
		kip.KinFirstName,
		kip.KinLastName,
		@unregisteredRegistrationLevelId,
		kip.KinPhone,
		kip.KinPostcode,
		kip.KinCity,
		kip.KinState,
		kip.KinCountry,
		1,
		kip.PatientNumber
	FROM #KinInsertPrep kip

DECLARE @InsertedKinCount INT = (SELECT COUNT(1) FROM #KinInsertPrep)
IF @InsertedKinCount IS NULL SET @InsertedKinCount = 0

INSERT INTO dbo.PersonLink ([PatientId], [LinkedPersonId], [RelationshipTypeId], [PrimaryCaregiver], [RelationshipDetails], [MigrationSourceId])
	SELECT
		kip.PatientRecordNum AS PatientId,
		kip.KinRecordNum     AS LinkedPersonId,
		rt.Id                AS RelationshipTypeId,
		0                    AS PrimaryCaregiver,
		CASE WHEN rt.Id IS NULL THEN kip.KinRelationship ELSE NULL END AS RelationshipDetails,
		kip.PatientNumber    AS MigrationSourceId
	FROM #KinInsertPrep kip
	LEFT JOIN dbo.RelationshipType rt
		ON rt.[Description] = kip.[KinRelationship] COLLATE DATABASE_DEFAULT AND rt.[Deleted] = 0

SET @nextDebtorRecordNumber = @nextDebtorRecordNumber + @InsertedPatientCount + @InsertedKinCount
SET @nextDebtorContactRecordNumber = @nextDebtorContactRecordNumber + @InsertedContactCount

IF OBJECT_ID('tempdb..#ToInsert') IS NOT NULL DROP TABLE #ToInsert
IF OBJECT_ID('tempdb..#KinCandidates') IS NOT NULL DROP TABLE #KinCandidates
IF OBJECT_ID('tempdb..#KinInsertPrep') IS NOT NULL DROP TABLE #KinInsertPrep
IF OBJECT_ID('tempdb..#RegistrationLevelMapping') IS NOT NULL DROP TABLE #RegistrationLevelMapping

UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextDebtorRecordNumber
	WHERE [FileName] = 'DEBTOR4' AND [lSiteID] = @siteId

UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextDebtorContactRecordNumber
	WHERE [FileName] = 'DCONTACT' AND [lSiteID] = @siteId


/*
-- representative data from this migration - run this before and after making any optimisations, outputting
-- 'results to file', then compare the before and after files to verify that the optimisation hasn't
-- introduced any changes to the data

SELECT tPatient.[firstName] + ' ' + tPatient.[lastName] AS 'Patient',
		tLinkedPerson.[firstName] + ' ' + tLinkedPerson.[lastName] AS 'Linked Person',
		tPersonLink.[PrimaryCaregiver], tPersonLink.[RelationshipDetails]
	FROM dbo.PersonLink AS tPersonLink
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[RecordNum] = tPersonLink.[PatientId]
	INNER JOIN dbo.DEBTOR4 AS tLinkedPerson ON tLinkedPerson.[RecordNum] = tPersonLink.[LinkedPersonId]

SELECT [ridPatient], [contact], [MigrationSourceId]
	FROM dbo.DCONTACT
	ORDER BY [MigrationSourceId], [ridPatient], [contact]

SELECT tPatient.[code], [Value], tDemographicHistory.[MigrationSourceId]
	FROM dbo.PatientDemographicHistory AS tDemographicHistory
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[RecordNum] = tDemographicHistory.[PatientId]
	ORDER BY tDemographicHistory.[MigrationSourceId]

SELECT [RecordNum], tPatient.[code], [title], [firstName], [lastName], [address1], [street2], [address2], [address3], [postCode1],
		[address4], [countryOfResidency], [homePhone], [phoneFax], COALESCE([workPhone], ''), COALESCE([workPhContact], ''),
		[phoneOther], [email], [dtBirth], [race], [dtEntry], [wAboriginality], [eligibilityCat], [bPaperRecordExists],
		tGender.[Description], tGenderPronoun.[Description], [type1], [type2], [dtInactive], tInactiveTypes.[Description],
		[wInactive], tRegLevel.[Description], [unregistered], tPatient.[MigrationSourceId]
	FROM dbo.DEBTOR4 AS tPatient
	LEFT JOIN dbo.Gender AS tGender ON [GenderId] = tGender.[Id]
	LEFT JOIN dbo.GenderPronoun AS tGenderPronoun ON [GenderPronounId] = tGenderPronoun.[Id]
	LEFT JOIN dbo.InactiveTypes AS tInactiveTypes ON [InactiveReason_Id] = tInactiveTypes.[Id]
	LEFT JOIN dbo.RegistrationLevel AS tRegLevel ON [RegistrationLevelId] = tRegLevel.[Id]
	ORDER BY tPatient.[MigrationSourceId]
*/
