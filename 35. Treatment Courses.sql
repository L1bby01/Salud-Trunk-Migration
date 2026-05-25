-- Treatment Courses

IF COL_LENGTH('dbo.CourseOfTreatmentType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CourseOfTreatmentType ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.CourseOfTreatmentType WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.CourseOfTreatmentClosedReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CourseOfTreatmentClosedReason ADD [MigrationSourceId] VARCHAR(1) DEFAULT NULL END
GO
DELETE FROM dbo.CourseOfTreatmentClosedReason WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.CourseOfTreatment', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CourseOfTreatment ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.CourseOfTreatment WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.CourseOfTreatment', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.CourseOfTreatment ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.CourseOfTreatment WHERE [MigrationSource2Id] IS NOT NULL
GO

IF  EXISTS (SELECT * FROM sys.objects WHERE OBJECT_ID = OBJECT_ID(N'[dbo].[ChangedCOTNumbers]') AND TYPE IN (N'U'))
DROP TABLE [dbo].[ChangedCOTNumbers]
GO

CREATE TABLE dbo.ChangedCOTNumbers
(	
	TXCOURSE_REF VARCHAR(10) collate database_default, 
	FundingScheme VARCHAR(10) collate database_default, 
	NEW_TXCOURSE_REF VARCHAR(10)  collate database_default, 
	PayerGroup VARCHAR(31) collate database_default,	
	ProviderFeeScheduleId UNIQUEIDENTIFIER,
)

IF  EXISTS (SELECT * FROM sys.objects WHERE OBJECT_ID = OBJECT_ID(N'[dbo].[ChangedCOTNumbersWithTreatment]') AND TYPE IN (N'U'))
DROP TABLE [dbo].[ChangedCOTNumbersWithTreatment]
GO

CREATE TABLE dbo.ChangedCOTNumbersWithTreatment
	(TXCOURSE_REF VARCHAR(10) collate database_default, 
	TreatmentRef VARCHAR(10) collate database_default,
	FundingScheme VARCHAR(10) collate database_default, 
	PayerGroup VARCHAR(31) collate database_default,	
	NEW_TXCOURSE_REF VARCHAR(10) collate database_default, 
	ProviderFeeScheduleId UNIQUEIDENTIFIER
	)
GO

-- treatment closed reasons
INSERT INTO dbo.CourseOfTreatmentClosedReason ([Code], [Description], [ActiveStatus], [MigrationSourceId])
	SELECT [REASON_CODE], [REASON_DESC], 0 /* active */, [REASON_CODE]
	FROM dbo.DHS_PAT_DISCHARGE_REASON


-- course of treatment types
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @courseOfTreatmentTypeGeneralId AS UNIQUEIDENTIFIER, @courseOfTreatmentTypeGeneralColour AS VARCHAR(7)
SELECT @courseOfTreatmentTypeGeneralId = [Id], @courseOfTreatmentTypeGeneralColour = [Colour]
	FROM dbo.CourseOfTreatmentType WHERE [Description] = 'General Treatment' OR [Description] = 'General'
IF @courseOfTreatmentTypeGeneralId IS NULL
BEGIN
	SET @courseOfTreatmentTypeGeneralId = NEWID()
	SET @courseOfTreatmentTypeGeneralColour = '#8B8B00' -- teal
	INSERT INTO dbo.CourseOfTreatmentType ([Id], [referenceCode], [Description], [ActiveStatus], [Colour], [MigrationSourceId])
		VALUES (@courseOfTreatmentTypeGeneralId, 'GEN', 'General Treatment', 0 /* active */, @courseOfTreatmentTypeGeneralColour, '')
END


DECLARE @SiteId int = dbo.fnSpark_GetSiteId()
DECLARE @SiteIdSuffix VARCHAR (5) = (select replicate('0', 5 - len(Cast(@SiteId as VARCHAR(5))))) + cast(@SiteId as VARCHAR(5))
DECLARE @HighestCourseRef INT = (SELECT MAX(REFERENCE_NO) from DHS_EM_TREATMENT_COURSES) 

INSERT INTO ChangedCOTNumbersWithTreatment
	SELECT tp.TXCOURSE_REF, tp.REFERENCE_NO, REPLACE(COALESCE(MAX(ts.RATE_SCHED_CODE),'REG'),'REG','REGULIER') as FundingScheme,
	null, null, null
	FROM DHS_EM_TREATMENT_PLANS tp
	JOIN DHS_EM_TREATMENT_STAGES ts ON tp.REFERENCE_NO = ts.TREATMENT_REF and ts.DATE_REMOVED IS NULL
	WHERE tp.DATE_REMOVED is null
	GROUP BY tp.TXCOURSE_REF, tp.REFERENCE_NO


;WITH COTFundingSchemes AS
(
	SELECT TXCOURSE_REF, FundingScheme
	FROM ChangedCOTNumbersWithTreatment 
	GROUP BY TXCOURSE_REF, FundingScheme 
),
AdditionalCourses AS 
(
	SELECT
	ROW_NUMBER() OVER (PARTITION BY TXCOURSE_REF ORDER BY FundingScheme) AS Additional
	,*
	FROM COTFundingSchemes
),
NumberedCourses AS 
(
	SELECT
		ROW_NUMBER() OVER (ORDER BY TXCOURSE_REF) AS Numbered,
		*
	FROM AdditionalCourses
	WHERE Additional <> 1
	UNION all
	SELECT 0,*
	FROM AdditionalCourses
	WHERE Additional = 1
)
UPDATE ChangedCOTNumbersWithTreatment SET NEW_TXCOURSE_REF = CASE WHEN Numbered = 0 THEN ct.TXCOURSE_REF
		ELSE REPLICATE('0',10 - LEN(@HighestCourseRef + Numbered)) + CAST(@HighestCourseRef + Numbered AS VARCHAR(10)) END
	FROM ChangedCOTNumbersWithTreatment ct
	JOIN NumberedCourses nc ON ct.TXCOURSE_REF = nc.TXCOURSE_REF AND ct.FundingScheme = nc.FundingScheme

CREATE NONCLUSTERED INDEX ChangedCotsWithTX ON ChangedCOTNumbersWithTreatment (TXCOURSE_REF, FundingScheme)

;With InsuranceCOTs as
(
	select TXCOURSE_REF, TREATMENT_REF, MAX(Insurer) as Insurer, MAX(PayerGroup) as PayerGroup 
	from
		(
			select bh.TXCOURSE_REF, bd.TREATMENT_REF, s.Account_no as Insurer, s.SUB_SCHEME as PayerGroup
			from DHS_BILLING_HEADERS bh
			JOIN DHS_BILLING_DETAILS bd on bd.DH_SYSTEMNO = bh.SYSTEM_NO and bd.BILL_AMOUNT <> 0
			JOIN 
				(SELECT ACCOUNT_NO, REFERENCE_NO, SUB_SCHEME from DHS_PAT_ACCOUNTS pa where  pa.ACCOUNT_TYPE = 'I' 
				and pa.inactive = 0 and pa.fin_hold = 0 and pa.DATE_REMOVED is null group by ACCOUNT_NO, REFERENCE_NO, SUB_SCHEME)s
					on s.ACCOUNT_NO = bh.ACCOUNT_NO AND s.REFERENCE_NO = bh.ACCOUNT_REF 
			GROUP BY bh.TXCOURSE_REF, bh.DOCUMENT_NO, bd.TREATMENT_REF, s.ACCOUNT_NO, s.SUB_SCHEME
		) q GROUP BY TXCOURSE_REF, TREATMENT_REF
)
UPDATE ctm set PayerGroup = ic.PayerGroup
from ChangedCOTNumbersWithTreatment ctm
join InsuranceCOTs ic on ctm.TXCOURSE_REF = ic.TXCOURSE_REF 

UPDATE ChangedCOTNumbersWithTreatment SET ProviderFeeScheduleId = pfs.Id
	FROM ChangedCOTNumbersWithTreatment cc
	LEFT JOIN ProviderFeeSchedule pfs ON pfs.Code = COALESCE(cc.PayerGroup, cc.FundingScheme)

INSERT INTO ChangedCOTNumbers
	SELECT TXCOURSE_REF, FundingScheme, NEW_TXCOURSE_REF, MAX(PayerGroup) as PayerGroup,  
	MAX(ProviderFeeScheduleId) as ProviderFeeScheduleId
	FROM ChangedCOTNumbersWithTreatment 
	GROUP BY TXCOURSE_REF, FundingScheme, NEW_TXCOURSE_REF


CREATE NONCLUSTERED INDEX SaludMigration_ChangedCOTNumbers_IX1 ON ChangedCOTNumbersWithTreatment
(TXCOURSE_REF, TreatmentRef) INCLUDE (NEW_TXCOURSE_REF, FundingScheme, PayerGroup, ProviderFeeScheduleId)

CREATE NONCLUSTERED INDEX SaludMigration_ChangedCOTNumbers_IX2 ON ChangedCOTNumbersWithTreatment
(TreatmentRef) INCLUDE (NEW_TXCOURSE_REF, FundingScheme, PayerGroup, ProviderFeeScheduleId)

INSERT INTO dbo.CourseOfTreatment ([PlanColour], [COTDate], [COTDateEntered], [Status], [EpisodeId], [ProviderId], [ClinicId],
		[FundingSchemeId], [ProviderFeeScheduleId], [CourseofTreatmentTypeId], [ClosedDate], [ClosedReasonId], [COTNumber], 
		[MigrationSourceId], [MigrationSource2Id])
	SELECT @courseOfTreatmentTypeGeneralColour,
		CAST(sTreatmentCourse.[DATE_STARTED] AS DATE), Tzdb.ConvertZone(sTreatmentCourse.[DATE_STARTED], @timezone, @timezone, 1, 1), 
		CASE WHEN sEpisodeHeader.[EPISODE_STATUS] = 'CL' OR sEpisodeHeader.[DISCHARGED] = -1 THEN 1 /* eChartTreatmentPlanStatus.Closed */ ELSE 0 /* eChartTreatmentPlanStatus.Open */ END,
		tEpisode.[Id], 'MIGRATION', COALESCE(sTreatmentCourse.LOCATION,'UDH'),
		COALESCE(PayerGroup, tFundingScheme.[Code], 'REGULIER'), COALESCE(cc.ProviderFeeScheduleId,pfs.Id), @courseOfTreatmentTypeGeneralId,
		CASE WHEN sEpisodeHeader.[EPISODE_STATUS] = 'CL' OR sEpisodeHeader.[DISCHARGED] = -1 THEN
			Tzdb.ConvertZone(COALESCE(sEpisodeHeader.[DISCHARGED_ON], sEpisodeHeader.[DATE_STAMP]), @timezone, @timezone, 1, 1) ELSE NULL END,
		tCourseOfTreatmentClosedReason.[Id],
		RIGHT(REPLICATE('0', 10) + CAST(COALESCE(cc.NEW_TXCOURSE_REF,sTreatmentCourse.REFERENCE_NO) AS NVARCHAR(10)), 10) + ':01010:' + RIGHT(REPLICATE('0', 5) + CAST(@siteId AS NVARCHAR(10)), 5),
		COALESCE(cc.NEW_TXCOURSE_REF,sTreatmentCourse.REFERENCE_NO), COALESCE(cc.FundingScheme,'REGULIER')
	FROM dbo.DHS_EM_TREATMENT_COURSES AS sTreatmentCourse
	LEFT JOIN ChangedCOTNumbers cc ON sTreatmentCourse.REFERENCE_NO = cc.TXCOURSE_REF 
	LEFT JOIN dbo.PROVIDER AS tFundingScheme ON tFundingScheme.[code] COLLATE DATABASE_DEFAULT = cc.FundingScheme
	INNER JOIN dbo.DHS_EPISODE_HEADER AS sEpisodeHeader ON sEpisodeHeader.[EPISODE_NO] = sTreatmentCourse.[EPISODE_NO]
	INNER JOIN dbo.Episode AS tEpisode ON sTreatmentCourse.[EPISODE_NO] = LEFT(tEpisode.[EpisodeNumber], 10) COLLATE DATABASE_DEFAULT
	LEFT JOIN dbo.CourseOfTreatmentClosedReason AS tCourseOfTreatmentClosedReason ON tCourseOfTreatmentClosedReason.[Code] COLLATE DATABASE_DEFAULT = sEpisodeHeader.[DISCHARGE_REASON]
	CROSS JOIN ProviderFeeSchedule pfs
	WHERE pfs.Code = 'REGULIER'
