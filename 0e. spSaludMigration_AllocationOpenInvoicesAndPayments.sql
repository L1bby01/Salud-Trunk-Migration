IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'dbo.spSaludMigration_AllocationOpenInvoicesAndPayments') AND TYPE IN (N'P', N'PC'))
	DROP PROCEDURE dbo.spSaludMigration_AllocationOpenInvoicesAndPayments
GO

CREATE PROCEDURE dbo.spSaludMigration_AllocationOpenInvoicesAndPayments (
	@user AS VARCHAR(31),
	@clinic AS VARCHAR(21),
	@patientId2 as varchar(25)
)
AS
	DECLARE @loopCount as int = 0;
	DECLARE @paymentId as varchar(25);
	DECLARE @patientId as varchar(25);
	DECLARE @cuPaymentOpen as numeric(18,4);
	DECLARE @allocation as dbo.ttTitanium_Allocations;
	DECLARE @cuPaymentAllocated as numeric(18,4);

	-- Allocate Payments and +ve Adjustments assumed to be refunds

	DECLARE PaymentCur CURSOR FOR 
	SELECT RecordNum,ridPatient,cuAmountOpen FROM TRANS4 
	WHERE lTrnsType = 86020 -- Payment
		AND cuAmountOpen < 0
		AND Deleted=0
		AND (ridPatient = @patientId2 OR @patientId2 IS NULL)
	ORDER BY ridPatient, dtTrns, CreatedDate

	OPEN PaymentCur
	FETCH NEXT FROM PaymentCur INTO @paymentId,@patientId,@cuPaymentOpen 
	WHILE @@FETCH_STATUS = 0 AND @loopCount <100
	BEGIN
		SET @loopCount = @loopCount +1
		IF @cuPaymentOpen < 0
		BEGIN
			DELETE FROM @allocation

			; WITH query as (
			select ridPatient, RecordNum,cuAmountOpen,ROW_NUMBER() OVER (ORDER BY ridPatient, dtTrns, CreatedDate) as rn 
				FROM TRANS4
				WHERE lTrnsType = 65539 -- Adjustment that are +ve
					AND cuAmountOpen > 0
					AND Deleted=0
			)
			INSERT INTO @allocation (transactionId,amount)
			SELECT x.RecordNum,  
				CASE WHEN x.TotalAmountOpen <= ABS(@cuPaymentOpen) THEN 0-q3.cuAmountOpen
					 WHEN x.TotalAmountOpen - q3.cuAmountOpen < ABS(@cuPaymentOpen) THEN 0-(ABS(@cuPaymentOpen) - (x.TotalAmountOpen - q3.cuAmountOpen))
					 ELSE 0-(x.TotalAmountOpen - ABS(@cuPaymentOpen)) END as modifiedcuAmountOpen
			FROM (
			select q1.ridPatient, q1.RecordNum, SUM(q2.cuAmountOpen) as TotalAmountOpen
			FROM query q1
			JOIN query q2 on q1.rn >= q2.rn AND q2.ridPatient = @patientId
			WHERE q1.ridPatient = @patientId
			GROUP BY q1.ridPatient,q1.RecordNum,q1.rn
			) x
			JOIN query q3 on q3.RecordNum = x.RecordNum
			where  x.TotalAmountOpen - q3.cuAmountOpen < ABS(@cuPaymentOpen)

			if EXISTS (SELECT 1 FROM @allocation)
			BEGIN
				EXEC spSaludMigration_CreateAllocation @paymentId, @user, @clinic, @patientId, @allocation

				SET @cuPaymentAllocated = (SELECT SUM(amount) from @allocation);
				-- payment amount open, spSaludMigration_CreateAllocation handles invoice/adjustment transaction
				UPDATE TRANS4 SET cuAmountOpen = cuAmountOpen - @cuPaymentAllocated WHERE RecordNum = @paymentId AND Deleted=0
			END

		END
		FETCH NEXT FROM PaymentCur INTO @paymentId,@patientId,@cuPaymentOpen
	END
	CLOSE PaymentCur
	DEALLOCATE PaymentCur

	-- allocate Payments and -ve Adjustments
	SET @loopCount = 0

	DECLARE @rowcount BIGINT = (SELECT COUNT(1) FROM TRANS4 
	WHERE lTrnsType IN (86020,65539)
		AND cuAmountOpen < 0
		AND Deleted=0
		AND (ridPatient = @patientId2 OR @patientId2 IS NULL)) 
	--PRINT 'Processing ' + CAST(@rowcount as varchar) + ' Payments and Adjustments';

	DECLARE CreditsCur CURSOR FOR 
	SELECT RecordNum,ridPatient,cuAmountOpen FROM TRANS4 
	WHERE lTrnsType IN (86020,65539) -- Payment , Adjustment that are -ve
		AND cuAmountOpen < 0
		AND Deleted=0
		AND (ridPatient = @patientId2 OR @patientId2 IS NULL)
	ORDER BY ridPatient, dtTrns, CreatedDate

	OPEN CreditsCur
	FETCH NEXT FROM CreditsCur INTO @paymentId,@patientId,@cuPaymentOpen 
	WHILE @@FETCH_STATUS = 0 AND @loopCount <100
	BEGIN
		SET @loopCount = @loopCount +1
		IF @cuPaymentOpen < 0
		BEGIN
			DELETE FROM @allocation

			; WITH query as (
			select ridPatient, RecordNum,cuAmountOpen,ROW_NUMBER() OVER (ORDER BY ridPatient, dtTrns, CreatedDate) as rn 
				FROM TRANS4
				WHERE lTrnsType IN (65537,65539) -- Invoice, Adjustment that are +ve
					AND cuAmountOpen > 0
					AND Deleted=0
			)
			INSERT INTO @allocation (transactionId,amount) -- allocation amounts are -ve
			SELECT x.RecordNum,  
				CASE WHEN x.TotalAmountOpen <= ABS(@cuPaymentOpen) THEN 0-q3.cuAmountOpen
					 WHEN x.TotalAmountOpen - q3.cuAmountOpen < ABS(@cuPaymentOpen) THEN 0-(ABS(@cuPaymentOpen) - (x.TotalAmountOpen - q3.cuAmountOpen))
					 ELSE 0-(x.TotalAmountOpen - ABS(@cuPaymentOpen)) END as modifiedcuAmountOpen
			FROM (
			select q1.ridPatient, q1.RecordNum, SUM(q2.cuAmountOpen) as TotalAmountOpen
			FROM query q1
			JOIN query q2 on q1.rn >= q2.rn AND q2.ridPatient = @patientId
			WHERE q1.ridPatient = @patientId
			GROUP BY q1.ridPatient,q1.RecordNum,q1.rn
			) x
			JOIN query q3 on q3.RecordNum = x.RecordNum
			where  x.TotalAmountOpen - q3.cuAmountOpen < ABS(@cuPaymentOpen)

			SET @rowcount = (SELECT COUNT(1) FROM @allocation);
			--PRINT CAST(@rowcount as varchar) + ' Allocations';

			if EXISTS (SELECT 1 FROM @allocation)
			BEGIN
				--SELECT @patientId as PatientId,@paymentId as PaymentId,@cuPaymentOpen as PaymentAmount,
				--	a.transactionId,a.amount,
				--	t4.cuAmount as InvoiceAmount,
				--	t4.cuAmountOpen as InvoiceAmountOpen 
				--	from @allocation as a
				--	JOIN TRANS4 t4 on t4.RecordNum = a.transactionId AND t4.Deleted=0
				EXEC spSaludMigration_CreateAllocation @paymentId, @user, @clinic, @patientId, @allocation

				-- payment amount open, spSaludMigration_CreateAllocation handles invoice/adjustment transaction
				SET @cuPaymentAllocated = (SELECT SUM(amount) from @allocation);
				UPDATE TRANS4 SET cuAmountOpen = cuAmountOpen - @cuPaymentAllocated WHERE RecordNum = @paymentId AND Deleted=0
			END

		END
		FETCH NEXT FROM CreditsCur INTO @paymentId,@patientId,@cuPaymentOpen
	END
	CLOSE CreditsCur
	DEALLOCATE CreditsCur
GO



