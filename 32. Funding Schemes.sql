-- Finance Migration - Funding Schemes, Insurers and Payer Groups
IF COL_LENGTH('dbo.USERPAYOR', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.USERPAYOR ADD [MigrationSource2Id] VARCHAR(43 /*31 + 1 + 11*/) DEFAULT NULL END
GO
DELETE FROM dbo.USERPAYOR WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.PROVIDER', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PROVIDER ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO

IF COL_LENGTH('dbo.PROVIDER', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PROVIDER ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO

DELETE FROM dbo.PROVIDER WHERE [MigrationSource2Id] IS NOT NULL OR [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.Insurer', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.Insurer ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.Insurer WHERE [MigrationSourceId] IS NOT NULL
GO
IF COL_LENGTH('dbo.PayerGroups', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PayerGroups ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.PayerGroups WHERE [MigrationSourceId] IS NOT NULL
GO

DECLARE @SiteId int = dbo.fnSpark_GetSiteId()
DECLARE @SiteIdSuffix VARCHAR (5) = (select replicate('0', 5 - len(Cast(@SiteId as VARCHAR(5))))) + cast(@SiteId as VARCHAR(5))

-- fix the zero file number issue in any of the funding scheme records copied from the target database
UPDATE dbo.PROVIDER SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00058:') WHERE [RecordNum] LIKE '%:00000:%'

-- funding schemes are only migrated if there were no funding schemes provided by the target database
IF (SELECT COUNT(1) FROM dbo.PROVIDER) = 0
BEGIN
	-- funding schemes
	UPDATE dbo.FILEINFO SET [NextRecordNum] = 0
		WHERE [FileName] = 'PROVIDER' AND [lSiteID] = @siteId

-- funding schemes
UPDATE dbo.FILEINFO SET [NextRecordNum] = 0
	WHERE [FileName] = 'PROVIDER' AND [lSiteID] = @siteId

-- General funding scheme is only migrated if there were no funding schemes provided by the target database
IF (SELECT COUNT(1) FROM dbo.PROVIDER) = 0
BEGIN
	-- funding schemes
	UPDATE dbo.FILEINFO SET [NextRecordNum] = 0 
		WHERE [FileName] = 'PROVIDER' AND [lSiteID] = @siteId

	-- create a general funding scheme only if we failed to migrate any other funding schemes
	
	IF (SELECT COUNT(1) FROM dbo.PROVIDER) = 0
		INSERT INTO dbo.PROVIDER ([RecordNum], [SiteID], [CreatedDate], [CreatedTime], [code], [description],
				[COTColour], [MigrationSourceId])
			VALUES ('0000000001:00058:' + REPLICATE('0', 5 - LEN(CAST(@siteId AS VARCHAR(5)))) + CAST(@siteId AS VARCHAR(5)),
				@siteId, GETDATE(), GETDATE(), 'GEN', 'General Treatment', 9145088 /* teal */, '')
	
	DECLARE @countFundingSchemes AS INT = (SELECT COUNT(1) FROM dbo.PROVIDER)
	UPDATE dbo.FILEINFO SET [NextRecordNum] = @countFundingSchemes
		WHERE [FileName] = 'PROVIDER' AND [lSiteID] = @siteId
END
END

-- Insurance records need to be added to PROVIDER and Insurer. Payer Group also need to be added.
IF NOT EXISTS (SELECT 1 from Insurer i join DHS_BM_DEBTORS d on d.CODE = i.Code)
BEGIN
DECLARE @NextRecordnum int = (select COALESCE(NextRecordNum,1000) from FILEINFO where FileName = 'PROVIDER' and lsiteId = @SiteId) + 1
update FILEINFO set NextRecordNum = @NextRecordnum where lSiteID = @SiteId and FileName = 'PROVIDER'

	INSERT INTO Insurer(Code, Description, MedicalInsurance, ERADifferences, EDIEligibility,
	EDIPredetermination, EDIPredeterminationMultiPage, EDIClaims, EDIClaimCOB, EDIClaimReversal, 
	EDIAttachment,EDIRequestOutstanding,EDIPaymentReconciliation, MaxClaimableTreatmentAgeDays, 
	COBOption,ActiveStatus, MigrationSourceId)
	
	SELECT distinct d.CODE,d.[DESCRIPTION],0,0,0,
		0,0,0,0,0,
		0,0,0,0,
		0,0, CODE
	FROM DHS_BM_DEBTORS d
	JOIN DHS_BM_DEBTOR_POLICIES dp ON d.CODE = dp.DEBTOR_CODE and dp.ACTIVE_STATUS = 0 
	WHERE d.ACTIVE_STATUS = 0 and NOT EXISTS (SELECT CODE from Insurer where Code = d.CODE)

	INSERT INTO PayerGroups (Code, [Description], InsurerId, StartDate, LineItemReconcillation, 
		DependentCovered, FixedFee, GroupType, PlanSubtype, InsuranceType, AdultSealantCovered, 
		TakeAssignment, AllVisits, ActiveStatus, MigrationSourceId)
	SELECT 
		dp.SCHEME_CODE, dp.[DESCRIPTION], i.Id, dp.DATE_START, 0,
		0,0,1,0,0,0,
		0,0,0, dp.DEBTOR_POLICY_ID
	FROM DHS_BM_DEBTOR_POLICIES dp
	JOIN Insurer i ON dp.DEBTOR_CODE = i.Code
	LEFT JOIN PayerGroups pg on pg.Code = dp.SCHEME_CODE and pg.InsurerId = i.Id and dp.DESCRIPTION = pg.Description
	WHERE dp.ACTIVE_STATUS = 0 and pg.Id is null

	INSERT INTO dbo.PROVIDER ([code], [description],[FundingSchemeClass], [CourseOfTreatmentReopen], [RecordNum], [SiteID], [CreatedDate], [CreatedTime], 
			MigrationSource2Id)
	SELECT d.CODE,d.[DESCRIPTION],3,1,
		replicate('0',10 - len(CAST(@NextRecordnum as VARCHAR(10)))) + CAST(@NextRecordnum as VARCHAR(10)) + ':00058:' + @SiteIdSuffix,
		@SiteId, 
		getdate(),
		getdate(),
		d.CODE
	FROM DHS_BM_DEBTORS d
	join (select DEBTOR_CODE FROM DHS_BM_DEBTOR_POLICIES where ACTIVE_STATUS = 0 GROUP BY DEBTOR_CODE) x
		ON x.DEBTOR_CODE = d.CODE
	WHERE ACTIVE_STATUS = 0 
	AND NOT EXISTS (SELECT CODE from PROVIDER p WHERE p.code = d.CODE)
END

	INSERT INTO dbo.FundingSchemeGroupPlanLink (FundingScheme, InsuranceGroupPlanId)
		SELECT p.Code, pg.Id
		FROM PayerGroups pg 
	JOIN Insurer i ON pg.InsurerId = i.Id
	JOIN PROVIDER p ON i.Code = p.code
	LEFT JOIN FundingSchemeGroupPlanLink fgl on fgl.FundingScheme = p.code and fgl.InsuranceGroupPlanId = pg.Id
	WHERE  fgl.Id is null

	-- give each active provider access to all active funding schemes
	;WITH CrossJoinProvidersAndFundingSchemes AS (
			SELECT 
				tProvider.[code] AS ProviderCode,
				tFundingScheme.[code] AS FundingSchemeCode,
				ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS RowNum
			FROM dbo.DENTIST4 tProvider
			CROSS JOIN dbo.PROVIDER tFundingScheme
			WHERE tProvider.[Deleted] = 0 AND tFundingScheme.[Deleted] = 0)
		INSERT INTO dbo.USERPAYOR ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [userCode], [payor],
				[MigrationSource2Id])
			SELECT REPLICATE('0', 10 - LEN(CAST([RowNum] AS VARCHAR(10))))  + CAST([RowNum] AS VARCHAR(10)) + ':00329:' 
				+ REPLICATE('0', 5 - LEN(CAST(@siteId AS VARCHAR(5)))) + CAST(@siteId AS VARCHAR(5)) AS [Recordnum],
				@siteId, 0, GETDATE(), GETDATE(), [ProviderCode], [FundingSchemeCode],
				[ProviderCode] + ',' + [FundingSchemeCode]
			FROM CrossJoinProvidersAndFundingSchemes cpf
			LEFT JOIN USERPAYOR up on cpf.FundingSchemeCode = up.payor and cpf.ProviderCode = up.userCode
			WHERE up.RecordNum IS NULL
			ORDER BY [ProviderCode]

	DECLARE @countUserPayors AS INT = (SELECT COUNT(1) FROM dbo.PROVIDER)
	UPDATE dbo.FILEINFO SET [NextRecordNum] = @countUserPayors
		WHERE [FileName] = 'USERPAYOR' AND [lSiteID] = @siteId