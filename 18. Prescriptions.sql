-- Prescriptions

/*

                DHS_DRUG_PRESCRIPTION_DRUGS          DHS_DRUG_DELIVERY         DHS_DRUG_PRODUCTS                   DHS_DRUG                 DHS_DRUG_TYPE
              [PRESCRIPTION_ID] [DELIVERY_ID]   [DELIVERY_ID] [PRODUCT_ID]   [PRODUCT_ID] [DRUG_ID]   [DRUG_ID] [INDICATION_ID] [TYPE_ID]     [TYPE_ID]
                    ^                ^               ^             ^              ^            ^          ^            ^            ^             ^
                    |                |               |             |              |            |          |            |            |             |
                    |                -----------------             ----------------            ------------            |            ---------------
                    |                                                                                                  |
                    v                                                                                                  v
    DHS_DRUG_PRESCRIPTIONS                                             DHS_DRUG_INSTRUCTIONS         DHS_DRUG_INDICATION
[HOSPITAL_NO] [PRESCRIPTION_ID]                                          [INSTRUCTION_ID]      [INSTRUCTION_ID] [INDICATION_ID]
                                                                               ^                     ?
                                                                               |                     |
                                                                               -----------------------
*/


/*                                                                                     
                                                                                       
     RxPatientPrescription       RxPatientPrescriptionMedicine                           RxMedicine                                   RxMedTradeName
            [Id]             [prescription_px_Id] [drug_detail_Id]    [Id] [dose_form_id] [unit_of_measurement_id] [trade_name_id]        [Id]
             ^                        ^                  ^             ^          ^                  ^                    ^                ^^
             |                        |                  |             |          |                  |                    |                ||
             --------------------------                  ---------------          |                  |                    ------------------|
                                                                                  |                  |                                      |
			                                                                      v                  v                                      |
                                                                                 [Id]               [Id]                                    |
                                                                               RxMedForm       RxUnitOfMeasure                              |
																			                                                                |
																																			|
                                         RxMedDirections       RxMedFamily            RxMedIngredient                 RxMedTradeIngredient  v
	                                          [Id]                [Id]             [drug_family_Id] [Id]       [drug_ingredient_Id] [trade_name_Id]
	                                                               ^                      ^          ^                  ^
                                                                   |                      |          |                  |
                                                                   ------------------------          --------------------
*/


IF COL_LENGTH('dbo.RxMedFamily', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedFamily ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedFamily WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxMedIngredient', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedIngredient ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedIngredient WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxMedTradeName', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedTradeName ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedTradeName WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxMedForm', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedForm ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedForm WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxUnitOfMeasure', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxUnitOfMeasure ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxUnitOfMeasure WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxMedTradeIngredient', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedTradeIngredient ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedTradeIngredient WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxMedDirections', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedDirections ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedDirections WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxMedicine', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxMedicine ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxMedicine WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxPatientPrescription', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxPatientPrescription ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxPatientPrescription WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.RxPatientPrescriptionMedicine', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.RxPatientPrescriptionMedicine ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.RxPatientPrescriptionMedicine WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.Encounter', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.Encounter ADD [MigrationSource3Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.Encounter WHERE [MigrationSource3Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.Episode', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.Episode ADD [MigrationSource3Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.Episode WHERE [MigrationSource3Id] IS NOT NULL
GO


-- medication family
;WITH DrugTypeWithRowNumber AS (
    SELECT [IS_ACTIVE], [TYPE_ID], [TYPE], ROW_NUMBER() OVER (PARTITION BY [TYPE] ORDER BY [TYPE_ID]) AS RowNum
		FROM dbo.DHS_DRUG_TYPE)
	INSERT INTO dbo.RxMedFamily ([tth_id], [description], [ActiveStatus], [MigrationSourceId])
		SELECT [TYPE_ID], 
			CASE 
				WHEN RowNum = 1 THEN [TYPE]
				ELSE [TYPE] + ' (' + CAST(RowNum AS VARCHAR(10)) + ')'
			END,
			CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END, [TYPE_ID]
		FROM DrugTypeWithRowNumber
		LEFT JOIN dbo.RxMedFamily AS tRxMedFamily ON tRxMedFamily.[description] COLLATE DATABASE_DEFAULT = [TYPE]
		WHERE tRxMedFamily.[description] IS NULL


-- medication ingredient
;WITH DrugWithRowNumber AS (
    SELECT [IS_ACTIVE], [TYPE_ID], [DRUG_ID], [DRUG_NAME], ROW_NUMBER() OVER (PARTITION BY [DRUG_NAME] ORDER BY [DRUG_ID]) AS RowNum
		FROM dbo.DHS_DRUG)
	INSERT INTO dbo.RxMedIngredient ([tth_id], [description], [drug_family_Id], [ActiveStatus], [MigrationSourceId])
		SELECT [DRUG_ID], 
			CASE 
				WHEN RowNum = 1 THEN LTRIM(RTRIM([DRUG_NAME]))
				ELSE LTRIM(RTRIM([DRUG_NAME])) + ' (' + CAST(RowNum AS VARCHAR(10)) + ')'
			END,
			tMedFamily.[Id], CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END, [DRUG_ID]
		FROM DrugWithRowNumber
		INNER JOIN dbo.RxMedFamily AS tMedFamily ON tMedFamily.[tth_id] = DrugWithRowNumber.[TYPE_ID]
		LEFT JOIN dbo.RxMedIngredient AS tRxMedIngredient ON tRxMedIngredient.[description] COLLATE DATABASE_DEFAULT = [DRUG_NAME]
		WHERE tRxMedIngredient.[description] IS NULL


-- medication trade name
;WITH DrugProductWithRowNumber AS (
    SELECT [IS_ACTIVE], [PRODUCT_ID], [PRODUCT_NAME], ROW_NUMBER() OVER (PARTITION BY [PRODUCT_NAME] ORDER BY [PRODUCT_ID]) AS RowNum
		FROM dbo.DHS_DRUG_PRODUCTS)
	INSERT INTO dbo.RxMedTradeName ([tth_id], [description], [ActiveStatus], [MigrationSourceId])
		SELECT [PRODUCT_ID], 
			CASE 
				WHEN RowNum = 1 THEN LTRIM(RTRIM([PRODUCT_NAME]))
				ELSE LTRIM(RTRIM([PRODUCT_NAME])) + ' (' + CAST(RowNum AS VARCHAR(10)) + ')'
			END,
			CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END, [PRODUCT_ID]
		FROM DrugProductWithRowNumber
		LEFT JOIN dbo.RxMedTradeName AS tRxMedTradeName ON tRxMedTradeName.[description] COLLATE DATABASE_DEFAULT = [PRODUCT_NAME]
		WHERE tRxMedTradeName.[description] IS NULL


-- medication form
INSERT INTO dbo.RxMedForm ([tth_id], [Description], [ActiveStatus], [MigrationSourceId])
	SELECT [INDICATION_ID], [INDICATION],
		CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END, [INDICATION_ID]
	FROM dbo.DHS_DRUG_INDICATION
	LEFT JOIN dbo.RxMedForm AS tRxMedForm ON tRxMedForm.[description] COLLATE DATABASE_DEFAULT = [INDICATION]
	WHERE tRxMedForm.[description] IS NULL


-- medication units of measure
;WITH DrugDeliveryWithRowNumber AS (
    SELECT [DELIVERY_ID], [DELIVERY], ROW_NUMBER() OVER (PARTITION BY [DELIVERY] ORDER BY [PRODUCT_ID]) AS RowNum
		FROM dbo.DHS_DRUG_DELIVERY)
	INSERT INTO dbo.RxUnitOfMeasure ([tth_id], [description], [ActiveStatus], [MigrationSourceId])
		SELECT [DELIVERY_ID], 
			CASE 
				WHEN RowNum = 1 THEN [DELIVERY]
				ELSE [DELIVERY] + ' (' + CAST(RowNum AS VARCHAR(10)) + ')'
			END,
			0 /* active */, [DELIVERY_ID]
		FROM DrugDeliveryWithRowNumber
		LEFT JOIN dbo.RxUnitOfMeasure AS tRxUnitOfMeasure ON tRxUnitOfMeasure.[description] COLLATE DATABASE_DEFAULT = [DELIVERY]
		WHERE tRxUnitOfMeasure.[description] IS NULL


-- medication trade ingredients
INSERT INTO dbo.RxMedTradeIngredient ([tth_id], [drug_ingredient_Id], [trade_name_Id], [MigrationSourceId])
	SELECT [PRODUCT_ID], tMedIngredient.[Id], tMedTradeName.[Id], [PRODUCT_ID]
	FROM dbo.DHS_DRUG_PRODUCTS AS sDrugProducts
	INNER JOIN dbo.RxMedIngredient AS tMedIngredient ON tMedIngredient.[tth_id] = sDrugProducts.[DRUG_ID]
	INNER JOIN dbo.RxMedTradeName AS tMedTradeName ON tMedTradeName.[tth_id] = sDrugProducts.[PRODUCT_ID]


-- medication directions
INSERT INTO dbo.RxMedDirections ([directions], [ActiveStatus], [MigrationSourceId])
	SELECT [INSTRUCTION_TEXT], CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END,
		[INSTRUCTION_ID]
	FROM dbo.DHS_DRUG_INSTRUCTIONS
	LEFT JOIN dbo.RxMedDirections AS tRxMedDirections ON tRxMedDirections.[directions] COLLATE DATABASE_DEFAULT = [INSTRUCTION_TEXT]
	WHERE tRxMedDirections.[directions] IS NULL


-- medicine
INSERT INTO dbo.RxMedicine ([tth_id], [dose], [url], [dose_form_id], [trade_name_id], [unit_of_measurement_id],
		[ActiveStatus], [MigrationSourceId])
	SELECT NULL, sDrugDelivery.[SUGGESTED_DOSAGE], sDrug.[URL], tMedForm.[Id], tMedTradeName.[Id], tUnitOfMeasure.[Id],
		0 /* active */, sDrugProduct.[PRODUCT_ID]
	FROM dbo.DHS_DRUG_PRODUCTS AS sDrugProduct
	INNER JOIN dbo.DHS_DRUG AS sDrug ON sDrug.[DRUG_ID] = sDrugProduct.[DRUG_ID]
	INNER JOIN dbo.DHS_DRUG_DELIVERY AS sDrugDelivery ON sDrugDelivery.[PRODUCT_ID] = sDrugProduct.[PRODUCT_ID]
	INNER JOIN dbo.DHS_DRUG_INDICATION AS sDrugIndication ON sDrugIndication.[INDICATION_ID] = sDrug.[INDICATION_ID]
	LEFT JOIN dbo.RxMedForm AS tMedForm ON tMedForm.[tth_id] = sDrug.[INDICATION_ID]
	LEFT JOIN dbo.RxMedTradeName AS tMedTradeName ON tMedTradeName.[tth_id] = sDrugProduct.[PRODUCT_ID]
	LEFT JOIN dbo.RxUnitOfMeasure AS tUnitOfMeasure ON tUnitOfMeasure.[tth_id] = sDrugDelivery.[DELIVERY_ID]


DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ()
DECLARE @nextEpisodeNumber AS INT = (SELECT [lLastNumUsed] FROM dbo.UID WHERE [wKey] = 74 AND [SiteID] = @siteId AND [Deleted] = 0)

INSERT INTO dbo.Episode ([EpisodeNumber], [Created], [Status], [ChartModel], [InitialContact], [UserId], [PatientId],
		[MigratedDescription], [MigrationSource3Id])
	SELECT REPLICATE('0', 10 - LEN(CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextEpisodeNumber AS VARCHAR(10))))
			+ CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextEpisodeNumber AS VARCHAR(10)) + ':01074:'
			+ REPLICATE('0', 5 - LEN(CAST(@siteId AS VARCHAR(5)))) + CAST(@siteId AS VARCHAR(5)),
		Tzdb.ConvertZone([PRESCRIPTION_DATE], @timezone, @timezone, 1, 1), 1 /* closed */, 0 /* patient */,
		1 /* self-referral */, [CREATED_BY], tPatient.[RecordNum],
		'Prescription ' + CAST([PRESCRIPTION_ID] AS VARCHAR(MAX)), sDrugPrescriptions.[PRESCRIPTION_ID]
	FROM dbo.DHS_DRUG_PRESCRIPTIONS AS sDrugPrescriptions
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sDrugPrescriptions.[HOSPITAL_NO]


DECLARE @highestEpisodeNumber AS INT = (SELECT CAST(LEFT((SELECT MAX([EpisodeNumber]) FROM dbo.Episode), 10) AS INT))
UPDATE dbo.UID SET [lLastNumUsed] = (@highestEpisodeNumber + 1) WHERE [wKey] = 74 AND [SiteID] = @siteId AND [Deleted] = 0


-- encounter type for prescriptions
DECLARE @encounterTypeId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.EncounterType WHERE [Description] = 'Prescription (Migrated)' AND [Deleted] = 0)
IF @encounterTypeId IS NULL
BEGIN
	SET @encounterTypeId = NEWID()
	INSERT INTO dbo.EncounterType ([Id], [Description], [InternalExternal], [ActiveStatus])
		VALUES (@encounterTypeId, 'Prescription (Migrated)', 0, 2 /* inactive */)
END


-- encounters
INSERT INTO dbo.Encounter ([EncounterDate], [EncounterNumber], [Status], [AuthStatus], [EpisodeId], [EncounterTypeId],
		[ClinicId], [ProviderId], [MigrationSource3Id])
	SELECT Tzdb.ConvertZone([PRESCRIPTION_DATE], @timezone, @timezone, 1, 1),
		1 /* will be re-numbered in a later migration */, 1 /* eEncounterStatus.Closed */,
		0 /* eAuthorisationStatus.NotRequired */, tEpisode.[Id], @encounterTypeId, 'UDH', tProvider.[code],
		[PRESCRIPTION_ID]
	FROM dbo.DHS_DRUG_PRESCRIPTIONS AS sDrugPrescriptions
	INNER JOIN dbo.Episode AS tEpisode ON tEpisode.[MigrationSourceId] = sDrugPrescriptions.[PRESCRIPTION_ID]
	LEFT JOIN dbo.DENTIST4 AS tProvider ON tProvider.[code] COLLATE DATABASE_DEFAULT = sDrugPrescriptions.[CREATED_BY]


-- patient prescription
INSERT INTO dbo.RxPatientPrescription ([tth_id], [authorised_by], [created_by_id], [cancelled_by],
		[date_authorised], [date_created], [last_updated], [PatientId], [is_authorised], [clinicCode], [Status], [EpisodeId],
		[EncounterId], [AuthStatus], [PrescriptionType], [MigrationSourceId])
	SELECT CAST([PRESCRIPTION_ID] AS BIGINT), [AUTHORISED_BY], [CREATED_BY],
		CASE WHEN [PRESCRIPTION_CANCELLED] = -1 THEN [CREATED_BY] ELSE NULL END,
		Tzdb.ConvertZone([AUTHORISED_DATE], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone([PRESCRIPTION_DATE], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone([AUTHORISED_DATE], @timezone, @timezone, 1, 1), tPatient.[RecordNum],
		CASE WHEN [AUTHORISED_DATE] IS NOT NULL THEN 1 /* authorised */ ELSE 0 /* not authorised */ END, 'UDH',
		CASE WHEN [PRESCRIPTION_CANCELLED] = -1 THEN 1000 /* voided */ ELSE 1 /* complete */ END, tEpisode.[Id], tEncounter.[Id],
		CASE WHEN [AUTHORISED_DATE] IS NULL THEN 0 /* not required */ ELSE 2 /* complete */ END, 0 /* standard */,
		CAST([PRESCRIPTION_ID] AS INT)
	FROM dbo.DHS_DRUG_PRESCRIPTIONS AS sDrugPrescriptions
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sDrugPrescriptions.[HOSPITAL_NO]
	INNER JOIN dbo.Episode AS tEpisode ON tEpisode.[MigrationSourceId] = CAST(sDrugPrescriptions.[PRESCRIPTION_ID] AS VARCHAR(MAX))
	INNER JOIN dbo.Encounter AS tEncounter ON tEncounter.[MigrationSource3Id] = CAST(sDrugPrescriptions.[PRESCRIPTION_ID] AS VARCHAR(MAX))


INSERT INTO dbo.RxPatientPrescription ([tth_id], [authorised_by], [created_by_id],
		[cancelled_by], [date_authorised], [date_created], [last_updated], [PatientId], [is_authorised],
		[clinicCode], [Status], [EpisodeId], [EncounterId], [AuthStatus], [PrescriptionType], [MigrationSourceId])
	SELECT CAST([PRESCRIPTION_ID] AS BIGINT), [AUTHORISED_BY], [CREATED_BY],
		CASE WHEN [PRESCRIPTION_CANCELLED] = -1 THEN [CREATED_BY] ELSE NULL END,
		Tzdb.ConvertZone([AUTHORISED_DATE], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone([PRESCRIPTION_DATE], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone([AUTHORISED_DATE], @timezone, @timezone, 1, 1), tPatient.[RecordNum],
		CASE WHEN [AUTHORISED_DATE] IS NOT NULL THEN 1 /* authorised */ ELSE 0 /* not authorised */ END, 'UDH',
		CASE WHEN [PRESCRIPTION_CANCELLED] = -1 THEN 1000 /* voided */ ELSE 1 /* complete */ END,
		tEpisode.[Id], tEncounter.[Id],
		CASE WHEN [AUTHORISED_DATE] IS NULL THEN 0 /* not required */ ELSE 2 /* complete */ END, 0 /* standard */,
		CAST([PRESCRIPTION_ID] AS INT)
	FROM dbo.DHS_DRUG_PRESCRIPTIONS AS sDrugPrescriptions
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sDrugPrescriptions.[HOSPITAL_NO]
	INNER JOIN dbo.Episode AS tEpisode ON tEpisode.[MigrationSourceId] = CAST(sDrugPrescriptions.[PRESCRIPTION_ID] AS VARCHAR(MAX))
	INNER JOIN dbo.Encounter AS tEncounter ON tEncounter.[MigrationSource3Id] = CAST(sDrugPrescriptions.[PRESCRIPTION_ID] AS VARCHAR(MAX))	


-- patient prescription medicine
INSERT INTO dbo.RxPatientPrescriptionMedicine ([Description], [Directions], [tth_id],
		[allow_subs], [drug_detail_id], [prescription_px_Id], [refills], [created_by], [date_created], [last_updated],
		[updated_by], [MigrationSourceId])
	SELECT 'Product: ' + sDrugProducts.[PRODUCT_NAME] + ', Delivery: ' + sDrugDelivery.[DELIVERY] + ', Indication: '
			+ sDrugIndication.[INDICATION] + ', Dosage: ' + sDrugPrescriptionDrugs.[ACTUAL_DOSAGE],
		sDrugPrescriptionDrugs.[INSTRUCTION], sDrugPrescriptions.[PRESCRIPTION_ID], 0, tMedicine.[Id], tPrescription.[Id],
		sDrugPrescriptionDrugs.[REPEAT_PRESCRIPTION], sDrugPrescriptions.[CREATED_BY],
		Tzdb.ConvertZone(sDrugPrescriptions.[PRESCRIPTION_DATE], @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone(sDrugPrescriptions.[PRESCRIPTION_DATE], @timezone, @timezone, 1, 1), sDrugPrescriptions.[CREATED_BY],
		CAST(sDrugPrescriptions.[PRESCRIPTION_ID] AS VARCHAR(MAX))
	FROM dbo.DHS_DRUG_PRESCRIPTIONS AS sDrugPrescriptions
	INNER JOIN dbo.DHS_DRUG_PRESCRIPTION_DRUGS AS sDrugPrescriptionDrugs ON sDrugPrescriptionDrugs.[PRESCRIPTION_ID] = sDrugPrescriptions.[PRESCRIPTION_ID]
	INNER JOIN dbo.DHS_DRUG_DELIVERY AS sDrugDelivery ON sDrugDelivery.[DELIVERY_ID] = sDrugPrescriptionDrugs.[DELIVERY_ID]
	INNER JOIN dbo.DHS_DRUG_PRODUCTS AS sDrugProducts ON sDrugProducts.[PRODUCT_ID] = sDrugDelivery.[PRODUCT_ID]
	INNER JOIN dbo.DHS_DRUG AS sDrug ON sDrug.[DRUG_ID] = sDrugProducts.[DRUG_ID]
	INNER JOIN dbo.DHS_DRUG_INDICATION AS sDrugIndication ON sDrugIndication.[INDICATION_ID] = sDrug.[INDICATION_ID]
	LEFT JOIN dbo.RxMedicine AS tMedicine ON tMedicine.[MigrationSourceId] = sDrugProducts.[PRODUCT_ID]
	LEFT JOIN dbo.RxPatientPrescription AS tPrescription ON tPrescription.[MigrationSourceId] = sDrugPrescriptions.[PRESCRIPTION_ID]
