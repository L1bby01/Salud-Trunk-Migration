-- Treatment Needs


IF COL_LENGTH('dbo.TreatmentNeed', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.TreatmentNeed ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.TreatmentNeed WHERE [MigrationSourceId] IS NOT NULL

IF COL_LENGTH('dbo.PatientTreatmentNeed', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PatientTreatmentNeed ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientTreatmentNeed WHERE [MigrationSourceId] IS NOT NULL


-- treatment needs are only migrated if there were no treatment needs provided by the target database
IF (SELECT COUNT(1) FROM dbo.TreatmentNeed) = 0
BEGIN
	-- treatment needs
	INSERT INTO dbo.TreatmentNeed ([WaitlistTypeId], [Description], [MigrationSourceId])
		SELECT tWaitlistType.[Id], tChartItem.[Description] + ' (' + sWaitlistTransactions.[WAITING_LISTS_CODE] + ')',
			sWaitlistTransactions.[TX_CODE]
		FROM dbo.DHS_WAITING_LISTS_TX AS sWaitlistTransactions
		INNER JOIN dbo.DHS_WAITING_LISTS AS sWaitlists ON sWaitlistTransactions.[WAITING_LISTS_CODE] = sWaitlists.[CODE]
		INNER JOIN dbo.WaitlistType AS tWaitlistType ON tWaitlistType.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sWaitlists.[CODE]
		INNER JOIN dbo.ChartItem AS tChartItem ON tChartItem.[Code] COLLATE DATABASE_DEFAULT = sWaitlistTransactions.[TX_CODE]
END

-- patient treatment needs
INSERT INTO dbo.PatientTreatmentNeed ([PatientId], [WaitlistEntryId], [TreatmentNeedId], [MigrationSourceId])
	SELECT tWaitlistEntry.[PatientId], tWaitlistEntry.[Id], tTreatmentNeed.[Id], sWaitlistTxDetail.[TXSTAGE_CODE]
	FROM dbo.WaitlistEntry AS tWaitlistEntry
	INNER JOIN dbo.WaitlistType AS tWaitlistType ON tWaitlistEntry.[WaitlistTypeId] = tWaitlistType.[Id]
	INNER JOIN dbo.DHS_WL_TX_DETAILS AS sWaitlistTxDetail ON sWaitlistTxDetail.[WL_NUMBER] COLLATE DATABASE_DEFAULT = tWaitlistEntry.[MigrationSourceId]
	INNER JOIN dbo.TreatmentNeed AS tTreatmentNeed ON tTreatmentNeed.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sWaitlistTxDetail.[TXSTAGE_CODE]
		AND tTreatmentNeed.[WaitlistTypeId] = tWaitlistType.[id]
