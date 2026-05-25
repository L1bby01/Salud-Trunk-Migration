--  Provider Fee Schedules Migration
DECLARE @StandardFeeSchedule varchar(10) = 'REGULIER'
DECLARE @SaludEntStandardFeeSchedule varchar(10) = 'REG'
-- Insurances
DECLARE @EffectiveDate DATE = (select top 1 ActiveDate from ProviderFeeScheduleInstance order by ActiveDate)

--Insurance Fee Schedules

	INSERT INTO ProviderFeeSchedule (Code, [Description], FeeSchedulePrices, ActiveStatus) 
	SELECT pg.Code, pg.Description, 2, 0
	FROM PayerGroups pg
	JOIN Insurer i ON pg.InsurerId = i.Id
	LEFT JOIN ProviderFeeSchedule pfs on pfs.Code = pg.Code 
	WHERE pfs.Id is null and pg.ActiveStatus = 0

	UPDATE pg SET MACFeeScheduleId = pfs.Id
	FROM PayerGroups pg
	JOIN ProviderFeeSchedule pfs on pfs.Code = pg.Code

-- Link Insurer funding scheme to payer groups
	INSERT INTO FundingSchemeGroupPlanLink ([FundingScheme], [InsuranceGroupPlanId])
	SELECT p.code, pg.Id
	FROM PROVIDER p
	JOIN Insurer i on i.Code = p.code and i.ActiveStatus = 0
	JOIN PayerGroups pg on pg.InsurerId = i.Id
	LEFT JOIN FundingSchemeGroupPlanLink fgl on fgl.FundingScheme = p.code and fgl.InsuranceGroupPlanId = pg.Id
	WHERE fgl.Id is null and p.Deleted = 0

-- Link fee schedules to non-insurance funding schemes
	INSERT INTO ProviderFeeSchedule (Code, [Description], FeeSchedulePrices, ActiveStatus)
	SELECT p.Code, p.Description, 1, 0
	FROM PROVIDER p
	JOIN DHS_RATE_SCHEDULES rs ON p.code = @SaludEntStandardFeeSchedule
	LEFT JOIN ProviderFeeSchedule pfs on pfs.Code = p.Code 
	WHERE pfs.Id is null and p.FundingSchemeClass <> 3 and p.Deleted in (0,2)

-- Link insurance funding schemes to fee schedules
	INSERT INTO FundingSchemeFeeScheduleLink ([FundingScheme], [FeeSchedule])
	SELECT p.code, COALESCE(pg.MACFeeScheduleId, pfs.Id)
	FROM PROVIDER p
	LEFT JOIN Insurer i ON i.Code = p.code
	LEFT JOIN PayerGroups pg on pg.InsurerId = i.Id
	JOIN ProviderFeeSchedule pfs on pfs.Code = pg.Code and pfs.ActiveStatus = 0
	LEFT JOIN FundingSchemeFeeScheduleLink fsl on fsl.FundingScheme = p.code and fsl.FeeSchedule =  COALESCE(pg.MACFeeScheduleId, pfs.Id)
	WHERE fsl.Id is null and p.Deleted = 0

 --Insert provider Fee Schedule Instances for all Provider Fee Schedules	
	INSERT INTO ProviderFeeScheduleInstance(ProviderFeeScheduleId, [Description], ActiveDate, Inactive)
	SELECT pf.Id, pf.[Description], @EffectiveDate, 0
	FROM ProviderFeeSchedule pf
	LEFT JOIN ProviderFeeScheduleInstance pfi on pf.Id = pfi.ProviderFeeScheduleId
	WHERE pf.ActiveStatus = 0 AND pfi.Id is null


--- Insurance Provider Fee Schedule Item and Fees migration  
--- Fees are percentages of the REGULIER (Standard) provider fee schedule fees

	INSERT INTO ProviderFeeScheduleItem(ProviderFeeScheduleInstanceId, ItemCode, PricingMethod, 
		TaxApplicability, StdTimeUnit, Permitted, ConsentNotRequired, NotClaimable, MouthAreaDetailLevel)
	SELECT 
		pfi.Id, x.ItemCode, x.PricingMethod, x.TaxApplicability, x.StdTimeUnit,
		x.Permitted, x.ConsentNotRequired, x.NotClaimable,x.MouthAreaDetailLevel
		
	FROM ProviderFeeSchedule pf
	JOIN PayerGroups pg on pf.Code = pg.Code
	JOIN ProviderFeeScheduleInstance pfi ON pfi.ProviderFeeScheduleId = pf.Id and pfi.Inactive = 0
	CROSS APPLY
		(SELECT itemcode, PricingMethod, TaxApplicability, StdTimeUnit, 
			Permitted, ConsentNotRequired, NotClaimable, MouthAreaDetailLevel
		FROM dbo.ProviderFeeSchedule pf 
		JOIN dbo.ProviderFeeScheduleInstance pfi ON pf.id = pfi.ProviderFeeScheduleId
		JOIN dbo.ProviderFeeScheduleItem pfii ON pfii.ProviderFeeScheduleInstanceId = pfi.id
		WHERE pf.code = @StandardFeeSchedule) x
	LEFT JOIN ProviderFeeScheduleItem pfii on pfii.ProviderFeeScheduleInstanceId = pfi.Id 
			AND pfii.ItemCode = x.ItemCode
	WHERE pfii.Id is null 

	INSERT INTO ProviderFeeScheduleItemFee (ProviderFeeScheduleItemId, PricingMethodCase, Fee, 
				PayerFee, MinQuantity, MaxQuantity, FeeScheduleItemCode)
	SELECT
		pfi.Id, x.PricingMethodCase, x.Fee, cast(y.[PERCENT] AS NUMERIC(18,4))/100 * x.Fee, 
		x.MinQuantity, x.MaxQuantity, case when coalesce(cigi.PrimaryChartItem,0) = 1 or Labitem = 1 then cig.Code end
	FROM ProviderFeeScheduleItem pfi
	JOIN ChartItem ci on pfi.ItemCode = ci.code and ci.ActiveStatus = 0
	LEFT JOIN ChartItemGroupItem cigi on cigi.ChartItemId = ci.Id and cigi.Deleted = 0
	LEFT JOIN ChartItemGroup cig on cigi.ChartItemGroupId = cig.Id and cig.ActiveStatus = 0 
	JOIN ProviderFeeScheduleInstance pfs ON pfi.ProviderFeeScheduleInstanceId = pfs.id and pfs.Inactive = 0
	JOIN ProviderFeeSchedule pf ON pfs.ProviderFeeScheduleId = pf.Id 
	JOIN PayerGroups pg on pg.Code = pf.Code 
	CROSS APPLY 
		(SELECT pfii.ItemCode, pff.fee, pff.MinQuantity, pff.MaxQuantity, pff.FeeScheduleItemCode, 
		pff.PricingMethodCase, CASE when ts.is_lab = -1 then 1 else 0 end AS Labitem
		FROM dbo.ProviderFeeSchedule pf 
		JOIN dbo.ProviderFeeScheduleInstance pfi ON pf.id = pfi.ProviderFeeScheduleId
		JOIN dbo.ProviderFeeScheduleItem pfii ON pfii.ProviderFeeScheduleInstanceId = pfi.Id
		JOIN dbo.DHS_TREATMENT_STAGES ts on pfii.ItemCode = ts.STAGE_CODE
		JOIN dbo.ProviderFeeScheduleItemFee pff ON pff.ProviderFeeScheduleItemId = pfii.id
		WHERE pf.code = @StandardFeeSchedule) x
	CROSS APPLY 
		(SELECT top 1 [PERCENT] FROM DHS_BM_DEBTOR_TREATMENTS dt WHERE dt.SCHEME_CODE = pf.code 
		AND dt.[PERCENT] <> 0) y
	LEFT JOIN ProviderFeeScheduleItemFee pff on pff.ProviderFeeScheduleItemId = pfi.Id
	WHERE x.ItemCode = pfi.ItemCode and pff.Id is null 

--- Fee schedule items and fees migration for standard funding schemes from DHS_RATE_SCHEDULE_DETAILS
-- (Don't do this any more as REGULIER is configured and the others are inactive)

	INSERT INTO ProviderFeeScheduleItem(ProviderFeeScheduleInstanceId, ItemCode, PricingMethod, 
		TaxApplicability, StdTimeUnit, Permitted, ConsentNotRequired, NotClaimable, MouthAreaDetailLevel)
	
	SELECT pfi.Id, rsd.TXSTAGE_CODE, 0 /* Per Item*/,0 /*Fee Includes Tax*/, 0, 1, 1, 0, 0 
	
	FROM DHS_RATE_SCHEDULE_DETAILS rsd
	JOIN ProviderFeeSchedule pf ON pf.Code = @StandardFeeSchedule
	JOIN ProviderFeeScheduleInstance pfi ON pfi.ProviderFeeScheduleId = pf.Id and pfi.Inactive = 0
	LEFT JOIN ProviderFeeScheduleItem pfii on pfii.ProviderFeeScheduleInstanceId = pfi.Id
		and pfii.ItemCode = rsd.TXSTAGE_CODE 
	WHERE pfii.Id IS NULL

	INSERT INTO ProviderFeeScheduleItemFee (ProviderFeeScheduleItemId, PricingMethodCase, Fee, 
				PayerFee, MinQuantity, MaxQuantity)
	SELECT pfii.Id, 0, rsd.AMOUNT, 0,0,0
	FROM DHS_RATE_SCHEDULE_DETAILS rsd
	JOIN ProviderFeeSchedule pf ON pf.Code = @SaludEntStandardFeeSchedule 
	JOIN ProviderFeeScheduleInstance pfi ON pfi.ProviderFeeScheduleId = pf.Id and pfi.Inactive = 0
	JOIN ProviderFeeScheduleItem pfii ON pfii.ProviderFeeScheduleInstanceId = pfi.Id
					and pfii.ItemCode = rsd.TXSTAGE_CODE
	LEFT JOIN ProviderFeeScheduleItemFee pff on pff.ProviderFeeScheduleItemId = pfii.Id
	WHERE pff.Id is null

-- Create new instances of all fee schedules to be used by the migration
-- Insert new Migration Fee Schedule Instances
;WITH StandardSchedules as
(
	SELECT replace(code, 'REGULIER','REG') AS SchemeCode, 'fs' AS FunderType
	FROM PROVIDER p
	WHERE EXISTS 
		(SELECT TOP 1 SCHEDULE_CODE FROM DHS_RATE_SCHEDULE_DETAILS WHERE SCHEDULE_CODE = REPLACE(p.code, 'REGULIER','REG'))
	UNION
	SELECT pg.code, 'i'
	FROM PayerGroups pg
	JOIN Insurer i ON pg.InsurerId = i.Id AND i.Code = 'RCSD'
)
INSERT INTO ProviderFeeScheduleInstance (ProviderFeeScheduleId, Description, ActiveDate, Inactive)
	SELECT pfs.Id, pfs.Code + 'Migration', @EffectiveDate, 2
	FROM StandardSchedules ss
	JOIN ProviderFeeSchedule pfs ON REPLACE(pfs.Code,'REGULIER','REG') = ss.SchemeCode

-- Determine all fees for migration purposes and assign the fees to the arbitrary Primary item in the group
;WITH StandardSchedules AS
(
	SELECT replace(code, 'REGULIER','REG') AS SchemeCode, 'fs' AS FunderType
	FROM PROVIDER p
	WHERE EXISTS 
		(SELECT TOP 1 SCHEDULE_CODE FROM DHS_RATE_SCHEDULE_DETAILS WHERE SCHEDULE_CODE = REPLACE(p.code, 'REGULIER','REG'))
	UNION
	SELECT pg.code, 'i'
	FROM PayerGroups pg
	JOIN Insurer i ON pg.InsurerId = i.Id AND i.Code = 'RCSD'
), 
ItemCodes AS 
(
	SELECT 
		ROW_NUMBER() OVER (PARTITION BY ts.CODE ORDER BY ts.STAGE_CODE) AS StageOrder,
		ts.CODE AS ItemGroup, 
		ts.STAGE_CODE AS StageCode
	FROM DHS_TREATMENT_STAGES ts 
),
PrimaryItems as
(
	SELECT ItemGroup, StageCode as PrimaryChartItem
	FROM ItemCodes
	WHERE StageOrder = 1
	
),
ItemCodesInSchedule
AS
(
	SELECT ss.SchemeCode, ic.ItemGroup, rsd.TXSTAGE_CODE as StageCode
	FROM StandardSchedules ss
	JOIN DHS_RATE_SCHEDULE_DETAILS rsd ON ss.FunderType = 'fs' AND ss.SchemeCode = rsd.SCHEDULE_CODE 
												OR  ss.FunderType = 'i' AND rsd.SCHEDULE_CODE = @SaludEntStandardFeeSchedule
	JOIN ItemCodes ic ON ic.StageCode = rsd.TXSTAGE_CODE 
)
SELECT
	ics.SchemeCode, ics.ItemGroup, ics.StageCode, COALESCE(feeAmount,0) AS FeeAmount, COALESCE(InsuranceAmount,0) AS InsuranceAmount
INTO #MigrationFees
FROM ItemCodesInSchedule ics

LEFT JOIN 
	(SELECT ss.SchemeCode, pr.ItemGroup, pr.PrimaryChartItem,
	SUM(AMOUNT) AS FeeAmount,
	SUM(CASE WHEN y.pc is null THEN 0 ELSE CAST(y.pc AS NUMERIC(18,4))/100 * AMOUNT END) AS InsuranceAmount
	FROM StandardSchedules ss
	JOIN DHS_RATE_SCHEDULE_DETAILS rsd ON ss.FunderType = 'fs' AND ss.SchemeCode = rsd.SCHEDULE_CODE 
												OR ss.FunderType = 'i' AND  rsd.SCHEDULE_CODE = @SaludEntStandardFeeSchedule
	JOIN PrimaryItems pr ON rsd.TXSTAGE_CODE = pr.PrimaryChartItem
	OUTER APPLY (SELECT top 1 SCHEME_CODE,[PERCENT] AS pc FROM DHS_BM_DEBTOR_TREATMENTS dt 
								WHERE dt.SCHEME_CODE = ss.SchemeCode AND dt.[PERCENT] <> 0 ) y 
		
	GROUP BY ss.SchemeCode, pr.ItemGroup, pr.PrimaryChartItem) w ON ics.SchemeCode = w.SchemeCode
											and ics.StageCode = w.PrimaryChartItem
											and ics.ItemGroup = w.ItemGroup

INSERT INTO ProviderFeeScheduleItem(ProviderFeeScheduleInstanceId, ItemCode, PricingMethod, 
		TaxApplicability, StdTimeUnit, Permitted, ConsentNotRequired, NotClaimable)
		
SELECT pfsi.Id, StageCode, 0, 0, 0, 1, 1, 0
FROM #MigrationFees mf
join ProviderFeeScheduleInstance pfsi ON pfsi.Description = REPLACE(mf.SchemeCode,'REG','REGULIER') + 'Migration'
JOIN ProviderFeeSchedule pfs  ON pfs.Id = pfsi.ProviderFeeScheduleId

INSERT INTO ProviderFeeScheduleItemFee (ProviderFeeScheduleItemId, PricingMethodCase, Fee, 
				PayerFee, MinQuantity, MaxQuantity, FeeScheduleItemCode)
SELECT
pfi.Id, 0, FeeAmount, InsuranceAmount, 1, 1, mf.ItemGroup
FROM #MigrationFees mf
JOIN ProviderFeeScheduleItem pfi ON pfi.ItemCode  = mf.StageCode
JOIN ProviderFeeScheduleInstance pfsi ON pfi.ProviderFeeScheduleInstanceId = pfsi.Id
				and pfsi.Description = REPLACE(mf.SchemeCode,'REG','REGULIER') + 'Migration'
join ProviderFeeSchedule pfs ON pfs.Id = pfsi.ProviderFeeScheduleId

DROP TABLE #MigrationFees