IF COL_LENGTH('dbo.PaymentPlans', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PaymentPlans ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PaymentPlans WHERE [MigrationSourceId] IS NOT NULL
GO
-- 2 migrations sources for PlanInstalment
-- DHS_BILLING_HEADERS.SYSTEM_NO because it is unique
-- DHS_BILLING_HEADERS.DOCUMENT_NO - the Instalment Transaction in Salud Enterprise

IF COL_LENGTH('dbo.PlanInstalment', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PlanInstalment ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PlanInstalment WHERE [MigrationSourceId] IS NOT NULL
GO
IF COL_LENGTH('dbo.PlanInstalment', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PlanInstalment ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO

DECLARE @SiteId int = dbo.fnSpark_GetSiteId()
DECLARE @SiteIdSuffix VARCHAR (5) = (select replicate('0', 5 - len(Cast(@SiteId as VARCHAR(5))))) + cast(@SiteId as VARCHAR(5))
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @Today DATETIME = GETDATE()

DECLARE @BankNames TABLE (Bankcode nvarchar(3), BankName nvarchar(64))
insert into @BankNames
values
(N'001',N'Banque de Montréal'),
(N'002',N'Banque Nouvelle-Écosse'),
(N'003',N'Banque Royal du Canada'),
(N'004',N'Banque Toronto-Dominion'),
(N'006',N'Banque Nationale'),
(N'010',N'CIBC'),
(N'016',N'HSBC'),
(N'039',N'Banque Laurentienne'),
(N'540',N'Banque Manuvie'),
(N'614',N'Banque Tangerine'),
(N'815',N'Caisse Complexe Desjardins')

Insert into dbo.Bank ([BankIdCode], [BankName], [ActiveStatus])
select 
	bn.Bankcode,
	bn.BankName,
	0
from @BankNames bn
left join Bank b on bn.Bankcode = b.BankIdCode
where b.Id is null

DECLARE @NextPMETHODRecordnum INT = (select NextRecordNum from FILEINFO where FileName = 'PMETHOD' and lSiteID = @SiteId) 

;With PaymentMethodsNotPresent as
(
	select 
		row_number() over (order by PAYMENT_METHOD_DESCRIPTION) as RowCounter, 
		PAYMENT_METHOD_DESCRIPTION as Code
	FROM DHS_PAYMENT_METHODS pm
	left join PMETHOD p on p.code COLLATE French_CI_AI = pm.PAYMENT_METHOD_DESCRIPTION COLLATE French_CI_AI
	where pm.DISPLAY_IN_CONTRACT = -1 and p.code is null
)
insert into PMETHOD (code, bCashPayment, cuFees, wImportType, MethodType, IncludeInDeposits, Recordnum, CreatedDate,
CreatedTime, UpdateCount, Deleted, SiteID)
select 
	Code,
	0,0,0,
	case when Code like '%Cash%' then 1
	when Code like '%Comptant%' then 1
	when Code COLLATE French_CI_AI like '%Cheque%' then 2
	when Code COLLATE French_CI_AI like '%Prelevement banc%' then 6
	when Code like '%Direct Debit%' then 6
	else 0 end,
	1,
	replicate('0', 10 - len(cast((@NextPMETHODRecordnum + RowCounter) as varchar(10)))) 
		+ cast((@NextPMETHODRecordnum + RowCounter) as varchar(10))
		+ ':00044:' + @SiteIdSuffix,
	getdate(), GetDate(), 0, 0, @SiteId
from PaymentMethodsNotPresent pm	

DECLARE @OtherPaymentMethod VARCHAR(25) = (select top 1 Recordnum from PMETHOD where MethodType = 0)

insert into dbo.PaymentPlans ([Status], [UserId], [PatientId], [Description], [Details], [PlanDate], [CourseOfTreatmentId], 
[TotalAmount], [PaymentType], [PaymentPlanType], [Clinic], [PaymentPlanNumber], [ActivatedDate], 
[BankId], [AccountName], [AccountNumber], [PaymentMethod], [PlanContractId],[TransitCode], MigrationSourceId)
select
	case when cp.IS_DRAFT = -1 then 0 -- Pending
		 when cp.IS_STOPPED = -1 then 3	-- Inactive
		 else 1 end, --Active - Completed to be updated after PlanInstalment migration
	COALESCE(cp.CREATED_BY, 'MIGRATION'),
	d.RecordNum,
	'Migrated Payment Plan ' + cast(cp.CONTRACT_ID as VARCHAR(10)),
	'Migrated Payment Plan ' + cast(cp.CONTRACT_ID as VARCHAR(10)),
	COALESCE(cp.created_on, cp.START_DATE),
	ct.Id,
	cp.CONTRACT_AMOUNT,
	1, --Fixed Amount
	0, --Contract
	ct.ClinicId,
	replicate('0',10 - len(cast (cp.CONTRACT_ID as VARCHAR(10)))) + cast(cp.CONTRACT_ID as VARCHAR(10)) + ':01019:' + @SiteIdSuffix,
	cp.START_DATE,
	b.Id,
	cpb.HOLDER_FORENAME + ' ' + cpb.HOLDER_SURNAME,
	cpb.ACCOUNT_NO,
	COALESCE(p.Recordnum,@OtherPaymentMethod),
	null,
	cpb.NSC,
	cp.CONTRACT_ID

from DHS_CONTRACT_PAYMENT cp
join DEBTOR4 d on cp.HOSPITAL_NO = d.code
left join ChangedCOTNumbers cc on cp.TXCOURSE_REF = cc.TXCOURSE_REF
join CourseOfTreatment ct on coalesce (cc.NEW_TXCOURSE_REF, cp.TXCOURSE_REF) = left(ct.COTNumber,10)
left join DHS_CONTRACT_PAY_BANK cpb on cp.CONTRACT_ID = cpb.CONTRACT_ID
left join Bank b on right(ltrim(rtrim(replace(replace(replace(replace(bank_code,char(34),''),'044','004'),'615','815'),'781','003'))),3) = b.BankIdCode
left join DHS_PAYMENT_METHODS pm on cp.PAY_METHOD_ID = pm.PAYMENT_METHOD_ID
left join PMETHOD p on p.code collate French_ci_ai = pm.PAYMENT_METHOD_DESCRIPTION  collate French_ci_ai

select
	bh.DOCUMENT_DATE as InstalmentDate,
	pp.Id as PaymentPlanId,
	bh.Amount,
	case	when bh.DOCUMENT_NO = '[PLANNED]' and DOCUMENT_DATE <= @Today then 0
			when bh.DOCUMENT_NO = '[PLANNED]' and DOCUMENT_DATE > @Today  then 1
			when w.DEBIT_NUMBER IS NOT null and w.Allocation < bh.AMOUNT then 2
			else 3 end as [Status],
	1 as Confirmed,
	0 as InitialDeposit,
	row_number() over (partition by cp.CONTRACT_ID order by DOCUMENT_DATE) as ContractInstalmentNumber,
	row_number() over (order by DOCUMENT_DATE) as InstalmentNumber,
	0 as TransmitStatus,
	bh.SYSTEM_NO as MigrationSourceId,
	bh.DOCUMENT_NO as MigrationSource2Id

INTO #Instalments
from DHS_BILLING_HEADERS bh 
join DHS_CONTRACT_PAYMENT cp on cp.TXCOURSE_REF = bh.TXCOURSE_REF and cp.IS_STOPPED = 0
join PaymentPlans pp on pp.MigrationSourceId = cp.Contract_Id
left join DHS_TRANSACTIONS t on bh.DOCUMENT_NO = t.TXN_NUMBER
left join
	(select DEBIT_NUMBER, SUM(AMOUNT) as Allocation from DHS_TXN_ALLOCATIONS_LOG where DATE_REMOVED is null group by DEBIT_NUMBER) w ON w.DEBIT_NUMBER = bh.DOCUMENT_NO

INSERT INTO dbo.PlanInstalment ([InstalmentDate], [PaymentPlanId], [Amount], [Description], [Status], [Confirmed], [InitialDeposit], 
	[InstalmentNumber], MigrationSourceId, MigrationSource2Id)
SELECT
	InstalmentDate,
	PaymentPlanId,
	Amount,
	'Instalment ' + cast(ContractInstalmentNumber as VARCHAR(3)),
	Status, 
	Confirmed,
	InitialDeposit,
	REPLICATE('0', 10 - len(cast(InstalmentNumber as VARCHAR(10)))) +  cast(InstalmentNumber as VARCHAR(10)) + ':01020:' + @SiteIdSuffix as InstalmentNumber,
	MigrationSourceId,
	MigrationSource2Id 
FROM #Instalments

-- Update PaymentPlans status to complete if all instalments are paid
update pp set pp.Status = case when i.id is null then 2 else 1 end
from PaymentPlans pp
left join PlanInstalment i on i.PaymentPlanId = pp.id and i.status <> 3 and i.Amount <> 0
where pp.status = 1

update cpi set PaymentPlanId = pp.Id
from ChartPatientItem cpi
join ChartPatientFee cpf on cpf.ChartPatientItemId = cpi.Id and coalesce(cpf.PatientFee,0) > 0
join courseOfTreatmentVisit cv on cpi.CourseOfTreatmentVisitId = cv.Id
join PaymentPlans pp on pp.CourseOfTreatmentId = cv.CourseOfTreatmentId
where cpi.ChartType = 0 

DROP TABLE #Instalments
GO

