IF COL_LENGTH('dbo.ChartPatientFee', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ChartPatientFee ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.ChartPatientFee WHERE [MigrationSourceId] IS NOT NULL
go


IF COL_LENGTH('dbo.InvoiceLine', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.InvoiceLine ADD [MigrationSourceId] uniqueidentifier DEFAULT NULL END
GO
DELETE FROM dbo.InvoiceLine WHERE [MigrationSourceId] IS NOT NULL
go

IF COL_LENGTH('dbo.InvoiceLine', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.InvoiceLine ADD [MigrationSource2Id] VARCHAR(25) DEFAULT NULL END
GO

DROP INDEX IF EXISTS IDX_SaludMigration_TRANS4 ON [dbo].[TRANS4]
GO
CREATE NONCLUSTERED INDEX IDX_SaludMigration_TRANS4 ON [dbo].[TRANS4]
(
	[MigrationSourceId] ASC
)
INCLUDE([RecordNum]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO

DROP INDEX IF EXISTS IDX_SaludMigration_ChartPatientItem ON [dbo].ChartPatientItem
GO
CREATE NONCLUSTERED INDEX IDX_SaludMigration_ChartPatientItem ON [dbo].ChartPatientItem
(
	ChartType, MigrationSource3Id ASC
)
INCLUDE(Id, EncounterCompletedId, EncounterPlannedId, ProviderCompletedId, ProviderPlannedId, EpisodeId,
ChartItemCode, ChartItemId) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO

-- The migration needs to treat Chart Items that are no longer configured in groups belonging to a group if the chart item code 
-- indicates it was part of a group - Montreal has started to change Chart Items to satisfy insurance requirements.
-- Create each TREATMENT_REF as a group and assign the first ChartPatientItem in the group as the Primary

UPDATE  cpi SET PrimaryChartItem = CASE WHEN cpi.Id = w.ChartPatientItemId THEN 1 ELSE 0 END
FROM ChartPatientItem cpi
CROSS APPLY
	(SELECT Top 1 Id as ChartPatientItemId from ChartPatientItem cp where cp.MigrationSource3Id = cpi.MigrationSource3Id
		and ChartType = 0 order by coalesce(DateCompleted, DatePlanned)) w
WHERE cpi.ChartType = 0
GO

DECLARE @SiteId int = dbo.fnSpark_GetSiteId()
DECLARE @SiteIdSuffix VARCHAR (5) = (select replicate('0', 5 - len(Cast(@SiteId as VARCHAR(5))))) + cast(@SiteId as VARCHAR(5))
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

select 
	t.ACCOUNT_TYPE, t.COURSE_REF, bh.DOCUMENT_NO, bd.TREATMENT_REF, bd.TXSTAGE_CODE,
	coalesce(REPLACE(x.Funder,'REG','REGULIER'),'REGULIER') as funder,
	SUM(bd.Bill_amount) as Amount
into #BillingDetails
from DHS_BILLING_DETAILS bd
join DHS_BILLING_HEADERS bh on bd.DH_SYSTEMNO = bh.SYSTEM_NO
join DHS_EM_TREATMENT_PLANS tp on tp.REFERENCE_NO = bd.TREATMENT_REF and tp.TXCOURSE_REF = bh.TXCOURSE_REF
		and tp.DATE_REMOVED is null
join DHS_TRANSACTIONS t on t.TXN_NUMBER = bh.DOCUMENT_NO and t.TXN_TYPE = 'BI' and TXN_AMOUNT <> 0
outer apply
	(select max(RATE_SCHED_CODE) as Funder from DHS_EM_TREATMENT_STAGES ts where ts.TREATMENT_REF = bd.TREATMENT_REF) x
where bd.TREATMENT_REF <> '000000000A' and bd.BILL_AMOUNT <> 0
group by t.ACCOUNT_TYPE,  t.COURSE_REF, bh.DOCUMENT_NO, bd.TREATMENT_REF, bd.TXSTAGE_CODE, Funder


CREATE NONCLUSTERED INDEX BillingDetails_IDX1 ON #BillingDetails (Treatment_Ref) 
	INCLUDE (ACCOUNT_TYPE,  Amount, TXSTAGE_CODE)

;With TreatmentRefSummary
as
(
	select cc.NEW_TXCOURSE_REF + ':01010:00000' as COTNumber, bd.TREATMENT_REF, bd.TXSTAGE_CODE,
	MIN(cc.ProviderFeeScheduleId) as ProviderFeeScheduleId,
	max(case when bd.ACCOUNT_TYPE = 'i' then t.RecordNum end) as ridFunderTrns, 
	max(case when bd.ACCOUNT_TYPE = 'p' then t.RecordNum end) as ridPatientTrns, 
	sum(bd.Amount) AS TotalAmount,
	SUM(case when bd.ACCOUNT_TYPE = 'P' then bd.Amount end) AS PatientAmount,
	SUM(case when bd.ACCOUNT_TYPE = 'I' then bd.Amount end) AS FunderAmount
	from #BillingDetails bd
	join ChangedCOTNumbers cc on cc.TXCOURSE_REF = bd.COURSE_REF 
			and bd.funder = cc.FundingScheme 
	join TRANS4 t on bd.DOCUMENT_NO = t.MigrationSourceId
	group by cc.NEW_TXCOURSE_REF, TREATMENT_REF, TXSTAGE_CODE
)
INSERT INTO dbo.ChartPatientFee 
([Status], [EpisodeId], [EncounterId], [ChartPatientItemId], [FundingSchemeId], [FunderCode], 
[BillingProvider], [ProviderFeeScheduleItemId], [FunderFeeScheduleItemId], 
[TransactionId], [PatientTransactionId], [FeeIncludesTax], [TotalFee], [PatientFee], [FunderFee], 
[PricingCount], [PricingMethod], [FeeOverride], [MigrationSourceId])
select
	case when trs.COTNumber is not null then 1 else 0 end,
	cpi.EpisodeId,
	coalesce(cpi.EncounterCompletedId, cpi.EncounterPlannedId) as EncounterId,
	cpi.Id,
	ct.FundingSchemeId,
	case when cpi.PrimaryChartItem = 1 then ts.code end,
	coalesce(cpi.ProviderCompletedId, cpi.ProviderPlannedId) as BillingProvider,
	pfi.Id as ProviderFeeScheduleItemId,
	null,
	trs.ridFunderTrns,
	trs.ridPatientTrns,
	case when pfi.TaxApplicability = 0 then 1 else 0 end,
	case when cpi.PrimaryChartItem = 1 then coalesce(trs.TotalAmount,0) else 0 end,
	case when cpi.PrimaryChartItem = 1 then coalesce(trs.PatientAmount,0) else 0 end,
	case when cpi.PrimaryChartItem = 1 then coalesce(trs.TotalAmount,0) - coalesce(trs.PatientAmount,0) else 0 end,
	0,
	coalesce(pfi.PricingMethod,0),
	0,
	cpi.MigrationSource2Id
from ChartPatientItem cpi
join DHS_TREATMENT_STAGES ts on cpi.ChartItemCode = ts.STAGE_CODE
join CourseOfTreatmentVisit cv on cpi.CourseOfTreatmentVisitId = cv.Id
join CourseOfTreatment ct on cv.CourseOfTreatmentId = ct.Id
left join TreatmentRefSummary trs on cpi.MigrationSource3Id = trs.TREATMENT_REF
left join ProviderFeeSchedule pfs on pfs.Id = coalesce(trs.ProviderFeeScheduleId, ct.ProviderFeeScheduleId)
left join ProviderFeeScheduleInstance pfsi on pfsi.ProviderFeeScheduleId = pfs.Id and right(pfsi.Description,9) = 'Migration'
left join ProviderFeeScheduleItem pfi on pfi.ProviderFeeScheduleInstanceId = pfsi.Id and pfi.ItemCode = cpi.ChartItemCode
left join ProviderFeeScheduleItemFee pff on pff.ProviderFeeScheduleItemId = pfi.Id

-- Patient Invoices

INSERT INTO dbo.InvoiceLine ([CompleteDate], [TransactionId], [Description], [CourseOfTreatmentId], 
[ChartPatientItemId],  [Line], [Provider], [ItemCode], [ToothText], 
[SurfacesText], [Count], [PricingMethod], [Fee], [PayerEstimated], [PatientAmount], 
[HybridAdjustment], [FundingScheme], [Clinic], 
[PrimaryChartItem], [Type], [AncillaryItemId], [AncillaryItemRID], MigrationSourceId, MigrationSource2Id)


SELECT
	coalesce (cpi.DateCompleted,t.dtTrns),
	t.RecordNum,
	cpi.ChartDescription,
	ct.Id,
	cpi.Id,
	ROW_NUMBER() 
		OVER (PARTITION BY t.Recordnum ORDER BY cpi.DateCompleted, DateCompletedEntered) RN,
	cpi.ProviderCompletedId,
	cpi.ChartItemCode,
	cpi.ToothText,
	cpi.SurfacesText,
	cpi.Quantity,
	cpf.PricingMethod,
	case when cpi.PrimaryChartItem = 1 then bd.Amount else 0 end,
	0,
	case when cpi.PrimaryChartItem = 1 then bd.Amount else 0 end,
	0,
	cpf.FundingSchemeId,
	cpi.ClinicCompletedId,
	cpi.PrimaryChartItem,
	1,
	null,
	null,
	cpf.Id,
	bd.DOCUMENT_NO
from #BillingDetails bd
join ChartPatientItem cpi on bd.TREATMENT_REF = cpi.MigrationSource3Id and ChartType = 0 
join ChartPatientFee cpf on cpf.ChartPatientItemId = cpi.Id
join ChartItem ci on cpi.ChartItemId = ci.Id
join TRANS4 t on t.MigrationSourceId = bd.DOCUMENT_NO
join CourseOfTreatment ct on ct.COTNumber = t.uidCOT
where bd.ACCOUNT_TYPE = 'p'

-- Insurance Invoices

INSERT INTO dbo.InvoiceLine ([CompleteDate], [TransactionId], [Description], [CourseOfTreatmentId], 
[ChartPatientItemId],  [Line], [Provider], [ItemCode], [ToothText], 
[SurfacesText], [Count], [PricingMethod], [Fee], [PayerEstimated], [PatientAmount], 
[HybridAdjustment], [FundingScheme], [Clinic], 
[PrimaryChartItem], [Type], [AncillaryItemId], [AncillaryItemRID], MigrationSourceId, MigrationSource2Id)
SELECT
	coalesce (cpi.DateCompleted,t.dtTrns),
	t.Recordnum,
	cpi.ChartDescription,
	ct.Id,
	cpi.Id,
	ROW_NUMBER() 
		OVER (PARTITION BY t.recordnum ORDER BY cpi.DateCompleted, DateCompletedEntered) RN,
	cpi.ProviderCompletedId,
	cpi.ChartItemCode,
	cpi.ToothText,
	cpi.SurfacesText,
	cpi.Quantity,
	cpf.PricingMethod,
	case when cpi.PrimaryChartItem = 1 then bd.Amount else 0 end,
	case when cpi.PrimaryChartItem = 1 then bd.Amount else 0 end,
	0,
	0,
	'RCSD',
	cpi.ClinicCompletedId,
	cpi.PrimaryChartItem,
	1,
	null,
	null,
	cpf.Id,
	bd.DOCUMENT_NO
from #BillingDetails bd
join ChartPatientItem cpi on bd.TREATMENT_REF = cpi.MigrationSource3Id and ChartType = 0
join ChartPatientFee cpf on cpf.ChartPatientItemId = cpi.Id
join ChartItem ci on cpi.ChartItemId = ci.Id
join TRANS4 t on t.MigrationSourceId = bd.DOCUMENT_NO
join CourseOfTreatment ct on ct.COTNumber = t.uidCOT
where bd.ACCOUNT_TYPE = 'i'

DROP TABLE #BillingDetails
GO
DROP INDEX IF EXISTS IDX_SaludMigration_ChartPatientItem ON ChartPatientItem
GO
DROP INDEX IF EXISTS IDX_SaludMigration_TRANS4 ON TRANS4
GO 

