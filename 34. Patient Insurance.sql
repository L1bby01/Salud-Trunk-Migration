IF COL_LENGTH('dbo.PatientInsurance', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PatientInsurance ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.PatientInsurance WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PatientInsuranceCover', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PatientInsuranceCover ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.PatientInsuranceCover WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.EmployerPlanLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.EmployerPlanLink ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.EmployerPlanLink WHERE [MigrationSourceId] IS NOT NULL
GO

	-- Migrate Patient Insurance details

	INSERT INTO EmployerPlanLink (PayerGroup,InsurerId, ActiveStatus, MigrationSourceId)
	SELECT [Code], InsurerId, 0, MigrationSourceId
	FROM PayerGroups

	IF NOT EXISTS (select Id from InsuranceTerminationReason where Description = 'Annulé')
	    Insert into InsuranceTerminationReason (Description, ActiveStatus)
			Values ('Annulé', 0)
	DECLARE @TerminationReasonId uniqueidentifier = (select Id from InsuranceTerminationReason where Description = 'Annulé')


	INSERT INTO PatientInsurance (EmployeeId, IsSuspended, PlanLinkId, EffectiveDate, CancelledDate,
		TerminationReasonId, PolicyNumber, TakeAssignment, MigrationSourceId)
	SELECT d.RecordNum, 0,  ep.Id, dr.DATE_FROM, 
	CASE WHEN dr.DATE_TO is not null and dr.DATE_TO < GETDATE() THEN DATE_TO END,
	CASE WHEN dr.DATE_TO is not null and dr.DATE_TO < GETDATE() THEN @TerminationReasonId END,
	pa.SUB_ID, 0, pa.PAT_ACCOUNTS_ID
	FROM DHS_PAT_ACCOUNTS pa
	JOIN DHS_PAT_AC_DATE_RANGES dr on dr.ACCOUNT_REF = pa.REFERENCE_NO and error = 0
	JOIN DEBTOR4 d ON pa.HOSPITAL_NO = d.code AND d.deleted = 0
	JOIN DHS_BM_DEBTORS db on pa.ACCOUNT_NO = db.CODE and db.TYPE = 'INS' and db.ACTIVE_STATUS = 0
	JOIN PayerGroups pg ON pa.SUB_SCHEME =pg.Code
	JOIN EmployerPlanLink ep ON ep.PayerGroup = pg.Code
	WHERE pa.INACTIVE = 0 AND pa.DATE_REMOVED is null

	INSERT INTO PatientInsuranceCover (PatientInsuranceId, PatientId, EffectiveDate, 
		SetSortOrder, CancelDate, bActive, TerminationReasonId, DependantPolicyNumber, MigrationSourceId)
	SELECT pin.id, EmployeeId, EffectiveDate, 
		row_number() over (partition by pin.EmployeeId order by pa.BILLING_SEQUENCE),
		pin.CancelledDate, 
		CASE WHEN pin.IsSuspended = 1 THEN 0 ELSE 1 END,
		pin.TerminationReasonId,
		case when pa.PX_IS_SUBSCRIBER = 0 then pa.SUB_ID end,  pa.PAT_ACCOUNTS_ID
	FROM PatientInsurance pin
	JOIN DEBTOR4 d ON d.recordnum = pin.EmployeeId
	JOIN DHS_PAT_ACCOUNTS pa ON pin.MigrationSourceId = pa.PAT_ACCOUNTS_ID


