-- Transactions
IF COL_LENGTH('dbo.TRANS4', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.TRANS4 ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.TRANS4 WHERE [MigrationSourceId] IS NOT NULL
go

IF COL_LENGTH('dbo.TRANS4', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.TRANS4 ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO

IF COL_LENGTH('dbo.TRANS4', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.TRANS4 ADD [MigrationSource3Id] VARCHAR(10) DEFAULT NULL END
GO

IF COL_LENGTH('dbo.TRNSALLO', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.TRNSALLO ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.TRNSALLO WHERE [MigrationSourceId] IS NOT NULL
go

DROP INDEX IF EXISTS IDX_SaludMigration_TRANS4 ON [dbo].[TRANS4]
GO
CREATE NONCLUSTERED INDEX IDX_SaludMigration_TRANS4 ON [dbo].[TRANS4]
(
	[MigrationSourceId] ASC
)
INCLUDE([RecordNum],[dtTrns], [lTrnsType]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO

DROP INDEX IF EXISTS SaludMigration_PlanInstalment_IDX1 ON [dbo].PlanInstalment
GO
CREATE NONCLUSTERED INDEX SaludMigration_PlanInstalment_IDX1 ON PlanInstalment
(
	MigrationSource2Id, [Status], PaymentPlanId
) INCLUDE (InstalmentNumber)
GO

DROP INDEX IF EXISTS SaludMigration_PaymentPlans_IDX1 ON [dbo].PaymentPlans
GO
CREATE NONCLUSTERED INDEX SaludMigration_PaymentPlans_IDX1 ON PaymentPlans
(
	CourseOfTreatmentId, [Status], [Id]
) INCLUDE (PaymentPlanNumber)
GO


DECLARE @SiteId int = dbo.fnSpark_GetSiteId()
DECLARE @SiteIdSuffix VARCHAR (5) = (select replicate('0', 5 - len(Cast(@SiteId as VARCHAR(5))))) + cast(@SiteId as VARCHAR(5))
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @HighestTRANS4Number int = (SELECT NextRecordNum FROM FILEINFO where FileName = 'TRANS4' and lSiteID = @SiteId)
DECLARE @HighestTRNSALLONumber int = (SELECT NextRecordNum FROM FILEINFO where FileName = 'TRNSALLO' and lSiteID = @SiteId)

-- ES Many of the CR (payment) transactions in Salud Enterprise have course_ref = null. 
-- Update as many as possible using the linked DR record.
-- Update DR Transactions in the same way as some of the DR adjustments have course_ref = null
UPDATE t SET COURSE_REF = t1.COURSE_REF
FROM DHS_TRANSACTIONS t
JOIN DHS_TRANSACTIONS t1 ON t.BI_NUMBER = t1.TXN_NUMBER
WHERE t.COURSE_REF IS NULL AND t.BI_NUMBER IS NOT NULL

UPDATE Cr SET COURSE_REF = Dr.COURSE_REF
FROM DHS_TRANSACTIONS Cr
JOIN DHS_TXN_ALLOCATIONS_LOG al ON al.CREDIT_NUMBER = Cr.TXN_NUMBER
JOIN DHS_TRANSACTIONS Dr ON Dr.TXN_NUMBER = al.DEBIT_NUMBER and Dr.COURSE_REF IS NOT NULL
WHERE Cr.COURSE_REF IS NULL

UPDATE Dr SET COURSE_REF = Cr.COURSE_REF
FROM DHS_TRANSACTIONS Dr
JOIN DHS_TXN_ALLOCATIONS_LOG al ON al.DEBIT_NUMBER = Dr.TXN_NUMBER
JOIN DHS_TRANSACTIONS Cr ON Cr.TXN_NUMBER = al.CREDIT_NUMBER and Cr.COURSE_REF IS NOT NULL
WHERE Dr.COURSE_REF IS NULL

DECLARE @TransactionTypeMapping TABLE(TXN_TYPE VARCHAR(5), DebitCredit VARCHAR(1), TransactionType INT, AdjustmentTypeId uniqueidentifier)
INSERT INTO @TransactionTypeMapping
SELECT 
	t.TXN_TYPE, 
	t.DEBIT_CREDIT_TXN,
	CASE 
		WHEN t.TXN_TYPE IN ('CN','SR','CR') THEN 86020
		WHEN t.TXN_TYPE IN ('BI') THEN 65537
		ELSE 65539 END,
	CASE WHEN t.TXN_TYPE not in ('CR','CN','SR','BI') THEN
		CASE	WHEN t.TXN_TYPE = 'BD'	THEN '996E284C-81FB-EF11-82BE-0050568E2E0D'
				WHEN t.TXN_TYPE = 'DJ'	THEN '66507745-81FB-EF11-82BE-0050568E2E0D'
				WHEN t.TXN_TYPE IN ('RD','RF') THEN 'BBF194E6-6762-F011-82C3-0050568E2E0D'
				WHEN t.TXN_TYPE = 'BR' THEN '221BD4B3-5F62-F011-82C3-0050568E2E0D'
				WHEN t.TXN_TYPE = 'WT' THEN '5F24BAA5-5F62-F011-82C3-0050568E2E0D'
				WHEN t.DEBIT_CREDIT_TXN = 'C' THEN '20EC2391-E3F9-EF11-82BE-0050568E2E0D'
		ELSE 'ADDDC27D-E3F9-EF11-82BE-0050568E2E0D'  END	
	ELSE NULL END
FROM DHS_TRANSACTION_TYPES t

SELECT 
	t.TXN_NUMBER COLLATE database_default AS TXN_NUMBER,
	ISNUMERIC(t.ACCOUNT_NO) AS PatTrns,
	MAX(COALESCE(cc.NEW_TXCOURSE_REF COLLATE database_default, bh.TXCOURSE_REF)) AS TXCOURSE_REF
INTO #TransactionCOTMapping
FROM DHS_TRANSACTIONS t
JOIN DHS_BILLING_HEADERS bh ON t.TXN_NUMBER = bh.DOCUMENT_NO
LEFT JOIN DHS_BILLING_DETAILS bd ON bd.DH_SYSTEMNO = bh.SYSTEM_NO AND bd.UPDATE_TYPE in ('a','u') AND bd.TREATMENT_REF <> '000000000A'
LEFT JOIN ChangedCOTNumbersWithTreatment cc ON cc.TXCOURSE_REF = bh.TXCOURSE_REF AND cc.Treatmentref = bd.TREATMENT_REF 
	AND cc.TXCOURSE_REF <> cc.NEW_TXCOURSE_REF
GROUP BY t.TXN_NUMBER, ISNUMERIC(t.ACCOUNT_NO)

CREATE NONCLUSTERED INDEX  TransactionCOTMapping_IX1 on #TransactionCOTMapping (TXN_NUMBER) INCLUDE (TXCOURSE_REF, PatTrns)

/*
CREATE TABLE #TRANS4Records([TransNumber] int,[lTrnsType] numeric(10, 0),[dtTrns] datetime,[uidInvNum] varchar(25),	
	[trnsRef] varchar(20),	[uidReceiptNum] varchar(25),[userComment_0] varchar(200),[dtEntry] datetime,
	[cuAmount] numeric(18, 4),	[provider] varchar(31),[enteredBy] varchar(31),	[uidCOT] varchar(25),
	[ridPatient] varchar(25),	[uidPlan] varchar(25),[AdjType] varchar(48), [clinic] varchar(11),
	[ClaimingFundingScheme] varchar(11),[TransactionTypeId] uniqueidentifier, [TransComment] nvarchar(2000),
	[uidAdjustmentNum] varchar(25),[uidInstalment] varchar(25),[MigrationSourceId] varchar(10))
*/
--INSERT INTO #TRANS4Records
SELECT 
	ROW_NUMBER() OVER (ORDER BY t.TXN_DATE, t.TXN_TIME) AS TransNumber,
	CASE WHEN InstInv.Id IS NOT NULL AND tm.TransactionType = 65537 THEN 65558 ELSE tm.TransactionType END AS lTrnsType,
	CAST(t.TXN_DATE AS DATE) AS dtTrns,
	CASE WHEN tm.TransactionType = 65537 THEN 
		'00' + right(t.TXN_NUMBER,8) + ':01007:' + @SiteIdSuffix END AS uidInvNum,
	CASE WHEN tm.TransactionType in (86020) THEN 
		CASE	WHEN td.CASH_AMOUNT > 0 THEN (SELECT top 1 code FROM PMETHOD WHERE MethodType = 1 AND Deleted = 0)
				WHEN td.CREDIT_AMOUNT > 0 THEN (SELECT top 1 code FROM PMETHOD WHERE MethodType = 4 AND Deleted = 0)
				WHEN td.CHEQUES_AMOUNT	> 0 THEN (SELECT top 1 code FROM PMETHOD WHERE MethodType = 2 AND Deleted = 0 )
				WHEN td.EPS_AMOUNT > 0 THEN (SELECT top 1 code FROM PMETHOD WHERE MethodType = 6 AND Deleted = 0)
		ELSE (SELECT top 1 code FROM PMETHOD WHERE MethodType = 0 and Deleted = 0) END
	ELSE NULL END AS trnsRef,
	CASE WHEN tm.TransactionType in (86020) THEN 
		'00' + RIGHT(t.TXN_NUMBER,8) + ':01006:' + @SiteIdSuffix END AS uidReceiptNum,
	ISNULL(d.title,'') + ' '  + d.firstName + ' ' + d.lastName AS userComment_0,
	CAST(CAST(t.TXN_DATE AS DATE) AS DATETIME) + CAST(CAST(t.TXN_TIME AS TIME) AS DATETIME) AS dtEntry, --Created 
	CASE WHEN tm.DebitCredit = 'C' THEN t.TXN_AMOUNT * -1 ELSE t.TXN_AMOUNT END AS cuAmount,
	COALESCE(dr.code, 'MIGRATION') AS [provider],
	COALESCE(t.RECORDED_BY, 'MIGRATION') AS enteredBy,
	ct.COTNumber AS uidCOT,
	d.RecordNum AS ridPatient,
	pp1.PaymentPlanNumber uidPlan,
	adj.[Description] AS AdjType,
	'UDH' AS clinic,
	case when i.Id is not null then case when t.ACCOUNT_TYPE = 'i' then i.code else 'REGULIER' end
				else ct.FundingSchemeId end as ClaimingFundingScheme,
	tt.Id AS TransactionTypeId,
	t.NOTES AS TransComment,
	CASE WHEN tm.TransactionType = 65539 THEN 
		'00' + RIGHT(t.TXN_NUMBER,8) + ':01017:' + @SiteIdSuffix END AS uidAdjustmentNum,
	InstInv.InstalmentNumber AS uidInstalment, 
	t.TXN_NUMBER AS MigrationSourceId,
	t.ACCOUNT_NO AS MigrationSource2Id,
	t.ACCOUNT_REF AS MigrationSource3Id
INTO #TRANS4Records
FROM DHS_TRANSACTIONS t
JOIN @TransactionTypeMapping tm ON t.TXN_TYPE = tm.TXN_TYPE
JOIN DEBTOR4 d ON t.HOSPITAL_NO = d.code and d.Deleted = 0
JOIN TransactionType tt ON tm.TransactionType = tt.[Type]
LEFT JOIN DENTIST4 dr ON dr.code = t.RECORDED_BY
LEFT JOIN AdjustmentType adj ON tm.AdjustmentTypeId = adj.Id
LEFT JOIN DHS_TRANSACTION_DETAILS td ON td.TXN_NUMBER = t.TXN_NUMBER
LEFT JOIN #TransactionCOTMapping tcm ON tcm.TXN_NUMBER = t.TXN_NUMBER AND ISNUMERIC(t.account_no) = tcm.PatTrns
LEFT JOIN CourseOfTreatment ct ON COALESCE(tcm.TXCOURSE_REF, t.COURSE_REF) = LEFT(ct.COTNumber,10) 
LEFT JOIN PaymentPlans pp1 ON pp1.CourseOfTreatmentId = ct.id AND pp1.[Status] IN (0,1,2)
LEFT JOIN Insurer i ON ct.FundingSchemeId = i.Code AND i.Deleted = 0
LEFT JOIN PlanInstalment InstInv ON t.TXN_NUMBER = InstInv.MigrationSource2Id AND InstInv.[Status] > 1

DROP TABLE #TransactionCOTMapping

INSERT INTO TRANS4 ([lTrnsType], [dtTrns], [uidInvNum], [trnsRef], [uidReceiptNum], [userComment_0],
	[dtEntry],  [cuAmount], [cuGSTAmount], [provider], [enteredBy], [cuAmountOpen], [lOtherType], 
	[bPrinted], [wMode], [uidCOT], [ridPatient], [uidPlan], [bResolved], [adjType], [clinic], 
	[bSummaryByClinic], [bAuthorityCancelled],[bWritingOffTransactions], [ClaimingFundingScheme], 
	[cuServiceCost], [TransactionTypeId], [TransComment], [uidAdjustmentNum], [uidInstalment], 
	[RecordNum], [CreatedDate], [CreatedTime], [UpdateCount], [Deleted], [SiteID], [MigrationSourceId], [MigrationSource2Id], [MigrationSource3Id])

SELECT  
	lTrnsType,	dtTrns,	uidInvNum, trnsRef,	uidReceiptNum, userComment_0,
	dtEntry, cuAmount, 0,	[provider],	enteredBy, 0, 0,
	0, 0, uidCOT, ridPatient, uidPlan, 0, AdjType, clinic,
	0, 0, 0, ClaimingFundingScheme,
	0, TransactionTypeId, TransComment, uidAdjustmentNum, uidInstalment,
	REPLICATE('0', 10 - LEN(CAST((TransNumber + @HighestTRANS4Number) AS VARCHAR(10)))) + CAST((TransNumber + @HighestTRANS4Number) AS VARCHAR(10)) + ':00008:' + @SiteIdSuffix,
	GETDATE(), GETDATE(), 0, 0, @SiteId, MigrationSourceId, MigrationSource2Id, MigrationSource3Id
FROM #TRANS4Records

DROP TABLE #TRANS4Records

SELECT
	ROW_NUMBER() OVER (ORDER BY al.SYSTEM_NO) AS RecordNo,
	tm1.TransactionType AS lCrTrnsType,
	dr.dtTrns AS dtCredit,
	dr.RecordNum AS ridCrTrns,
	tm2.TransactionType AS lDrTrnsType,
	cr.dtTrns AS dtDebit,
	cr.RecordNum AS ridDrTrns,
	al.ALLOC_DATE,
	al.AMOUNT *-1 AS Amount,
	cr.RecordNum AS ridClosingTrns,
	al.SYSTEM_NO AS MigrationSourceId
INTO #Allocations
from DHS_TXN_ALLOCATIONS_LOG al
LEFT JOIN TRANS4 dr ON al.DEBIT_NUMBER = dr.MigrationSourceId
LEFT JOIN TRANS4 cr ON al.CREDIT_NUMBER = cr.MigrationSourceId
JOIN @TransactionTypeMapping tm1 ON al.DEBIT_TYPE = tm1.TXN_TYPE
JOIN @TransactionTypeMapping tm2 ON al.CREDIT_TYPE = tm2.TXN_TYPE
WHERE al.DATE_REMOVED IS NULL

INSERT INTO dbo.TRNSALLO ([lDrTrnsType], [dtDebit], [ridDrTrns], [lCrTrnsType], [dtCredit], [ridCrTrns], [dtAlloc], [cuAmount], [ridClosingTrns], 
[wInvlLine], [cuTaxAmount], [RecordNum], [CreatedDate], [CreatedTime], [UpdateCount], [Deleted], [SiteID], [MigrationSourceId])
SELECT
	lDrTrnsType,
	dtDebit,
	ridDrTrns,
	lCrTrnsType, 
	dtCredit, 
	ridCrTrns,
	ALLOC_DATE,
	Amount,
	ridDrTrns,
	0,
	0,
	REPLICATE('0', 10 - LEN(CAST((Recordno + @HighestTRNSALLONumber) AS VARCHAR(10)))) + CAST((Recordno + @HighestTRNSALLONumber) AS VARCHAR(10)) + ':00071:' + @SiteIdSuffix,
	GETDATE(),
	GETDATE(),
	0,
	0,
	@SiteId,
	MigrationSourceId
FROM #Allocations
DROP TABLE #Allocations

UPDATE t4 SET cuAmountOpen = CASE WHEN t4.cuAmount + COALESCE(ta.cuAmount,0) > 0 THEN t4.cuAmount + COALESCE(ta.cuAmount,0) ELSE 0 END
FROM TRANS4 t4
LEFT JOIN TRNSALLO ta ON ta.ridCrTrns = t4.RecordNum

UPDATE t4 SET cuAmountOpen = CASE WHEN  t4.cuAmount - COALESCE(ta.cuAmount,0) < 0 THEN t4.cuAmount - COALESCE(ta.cuAmount,0) ELSE 0 END
FROM TRANS4 t4
LEFT JOIN TRNSALLO ta ON ta.ridDrTrns = t4.RecordNum

UPDATE pin SET [Status] = 3
FROM PlanInstalment pin
JOIN DHS_TRANSACTIONS t ON pin.MigrationSource2Id = t.TXN_NUMBER
JOIN TRANS4 t4 ON t4.MigrationSourceId = t.TXN_NUMBER AND cuAmountOpen = 0

DROP INDEX IF EXISTS SaludMigration_PlanInstalment_IDX1 ON [dbo].PlanInstalment
GO
DROP INDEX IF EXISTS IDX_SaludMigration_TRANS4 ON [dbo].[TRANS4]
GO
DROP INDEX IF EXISTS SaludMigration_PaymentPlans_IDX1 ON [dbo].PaymentPlans
GO