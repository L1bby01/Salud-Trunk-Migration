IF COL_LENGTH('dbo.TRANS4', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.TRANS4 ADD [MigrationSourceId] VARCHAR(14) DEFAULT NULL END
GO

IF COL_LENGTH('dbo.TRNSALLO', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.TRNSALLO ADD [MigrationSourceId] VARCHAR(14) DEFAULT NULL END
GO

IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'dbo.spSaludMigration_CreateAllocation') AND TYPE IN (N'P', N'PC'))
	DROP PROCEDURE dbo.spSaludMigration_CreateAllocation
GO

CREATE PROCEDURE dbo.spSaludMigration_CreateAllocation (
	@transaction AS VARCHAR(25),
	@user AS VARCHAR(31),
	@clinic AS VARCHAR(21),
	@debtor AS VARCHAR(25),				-- patient or funding scheme
	@allocations dbo.ttTitanium_Allocations READONLY)
AS
	DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ();
	DECLARE @siteSuffix as varchar(5) = RIGHT('00000'+ CAST(@siteId AS VARCHAR(5)),5);

	DECLARE @count AS INT = (SELECT COUNT(*) FROM @allocations)
	DECLARE @nextRecord TABLE ([NextRecordnum] NUMERIC(18,0))
	UPDATE dbo.FILEINFO SET [NextRecordnum] = [NextRecordnum] + @count
		OUTPUT deleted.[NextRecordnum] INTO @nextRecord
		WHERE [FileName] = 'TRNSALLO' AND [lSiteID] = @siteId
	DECLARE @nextAllocationRecordNumber AS INT = (SELECT TOP 1 [NextRecordnum] FROM @nextRecord)

	DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

	DECLARE @rowCounter AS INT = 0
	-- initialise a cursor for looping through the list of allocations
	DECLARE @allocationTransactionId AS VARCHAR(25), @allocationAmount AS MONEY
	DECLARE cur CURSOR FOR SELECT [transactionId], [amount] FROM @allocations
	OPEN cur
	FETCH NEXT FROM cur INTO @allocationTransactionId, @allocationAmount
	WHILE @@FETCH_STATUS = 0
	BEGIN
		SET @rowCounter += 1

		-- determine which transactions are the crediting and debiting transactions
		DECLARE @allocationTransactionAmount AS NUMERIC(10, 0) = (SELECT TOP 1 [cuAmount] FROM dbo.TRANS4 WHERE [Deleted] = 0 AND [RecordNum] = @allocationTransactionId)
		DECLARE @debitingTransaction AS VARCHAR(25), @creditingTransaction AS VARCHAR(25), @closingTransaction AS VARCHAR(25)
		IF @allocationTransactionAmount < 0
			SELECT @debitingTransaction = @allocationTransactionId, @creditingTransaction = @transaction
		ELSE
			SELECT @debitingTransaction = @transaction, @creditingTransaction = @allocationTransactionId

		-- for adjustments, the crediting transaction is always the closing transaction
		SET @closingTransaction = @creditingTransaction

		-- get the transaction type, posting date and id of the debiting transaction
		DECLARE @debitType AS NUMERIC(10, 0), @debitDate AS DATETIME, @debitId AS VARCHAR(25)
		SELECT TOP 1 @debitType = [lTrnsType], @debitDate = [dtTrns], @debitId = [RecordNum] FROM dbo.TRANS4 WHERE [Deleted] = 0 AND [RecordNum] = @debitingTransaction

		-- get the transaction type, posting date and id of the crediting transaction
		DECLARE @creditType AS NUMERIC(10, 0), @creditDate AS DATETIME, @creditId AS VARCHAR(25), @saludId AS VARCHAR(14)
		SELECT TOP 1 @creditType = [lTrnsType], @creditDate = [dtTrns], @creditId = [RecordNum], @saludId = [MigrationSourceId]
			FROM dbo.TRANS4 WHERE [Deleted] = 0 AND [RecordNum] = @creditingTransaction

		DECLARE @allocationDate AS DATETIME = CASE WHEN @creditDate > @debitDate THEN @creditDate ELSE @debitDate END

		-- create the allocation
		INSERT INTO dbo.TRNSALLO ([RecordNum], [SiteID], [Deleted], [CreatedDate], [CreatedTime], [lDrTrnsType], [dtDebit], [ridDrTrns],
			[lCrTrnsType], [dtCredit], [ridCrTrns], [dtAlloc], [cuAmount], [ridClosingTrns], [MigrationSourceId])
		VALUES (REPLICATE('0',10 - LEN(CAST(@nextAllocationRecordNumber + @rowCounter AS VARCHAR(10))))
				+ CAST(@nextAllocationRecordNumber + @rowCounter AS VARCHAR(10)) + ':00071:'
				+ @siteSuffix,
			@siteId, 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1),
			@debitType, @debitDate, @debitId, @creditType, @creditDate, @creditId,
			Tzdb.ConvertZone(@allocationDate, @timezone, @timezone, 1, 1), @allocationAmount, @closingTransaction, @saludId)

		UPDATE TRANS4 SET cuAmountOpen = cuAmountOpen + @allocationAmount WHERE RecordNum = @allocationTransactionId AND Deleted=0

		FETCH NEXT FROM cur INTO @allocationTransactionId, @allocationAmount
	END

	CLOSE cur
	DEALLOCATE cur
GO