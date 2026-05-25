IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'dbo.spSaludMigration_GetNextRecordNumIdOnly') AND TYPE IN (N'P', N'PC'))
	DROP PROCEDURE dbo.spSaludMigration_GetNextRecordNumIdOnly
GO

CREATE PROCEDURE dbo.spSaludMigration_GetNextRecordNumIdOnly (
	@tableName AS VARCHAR(25),
	@recordNumId AS INT OUTPUT)
AS
/**************************************************************************************************************************************************
Description:	Retrieve the record number id part of the next record number

Modification History
----------------------------------------------------------------------------------------------------------------------------------------------------
Date			Who		Version		What
----------------------------------------------------------------------------------------------------------------------------------------------------
2021-06-17		RMCD	1.0			Creation (copied from spSpark_GetNextRecordNum)
***************************************************************************************************************************************************/
BEGIN
	SET NOCOUNT ON

	DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID ()
	DECLARE @tableId AS INT = (SELECT TOP (1) [FileID] FROM dbo.FILEINFO WITH(NOLOCK) WHERE [FileName] = @tableName AND [lSiteID] = @siteID)

	DECLARE @newRecordNumId as numeric(10,0)
	UPDATE dbo.FILEINFO SET @newRecordNumId = COALESCE([NextRecordNum], 0) + 1, [NextRecordNum] = COALESCE([NextRecordNum], 0) + 1
	WHERE [FileName] = @tableName AND [lSiteID] = @siteID

	-- no record for this file name/site id in the table, so get the highest record number id from the records in the table,
	-- then add that number to the file info table
	if (@@ROWCOUNT = 0)
		BEGIN
			-- get the highest existing record number id from the table (for the given site id)
			DECLARE @res AS NVARCHAR(25), @RecordNum AS VARCHAR(25)
			DECLARE @ParmDefinition AS NVARCHAR(100) = N'@res NVARCHAR(25) OUTPUT'
			DECLARE @sql AS NVARCHAR(500) = N'SELECT @res = MAX([RecordNum]) FROM ' + @tableName + ' WHERE [SiteID] = ' + STR(@siteID)
			EXEC sp_executesql @sql, @ParmDefinition, @res = @RecordNum OUTPUT

			DECLARE @highestExistingRecordNumId AS NUMERIC(10,0) = COALESCE(CAST(SUBSTRING(@RecordNum, 1, 10) AS INT), 0)
			SET @tableId = COALESCE(CAST(SUBSTRING(@RecordNum, 12, 5) AS INT), 0)

			INSERT INTO dbo.FILEINFO ([FileName], [lSiteID], [UpdateCount], [NextRecordNum], [FileID])
			VALUES (@tableName, @siteID, 1, @highestExistingRecordNumId + 2, @tableId)

			SET @newRecordNumId = @highestExistingRecordNumId +1
		END

	SET NOCOUNT OFF

	SET @recordNumId = @newRecordNumId
END
