IF EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[dbo].[spSaludMigration_AlterTableNonClusteredIndex]') AND TYPE IN (N'P', N'PC'))
	DROP PROCEDURE [dbo].[spSaludMigration_AlterTableNonClusteredIndex]
GO

CREATE PROCEDURE [dbo].[spSaludMigration_AlterTableNonClusteredIndex](
    @TableName  	sysname,
    @Action         nvarchar(50)
)
WITH RECOMPILE
AS
/**************************************************************************************************************************************************
Description:	Batch alter non-clustered table index
**************************************************************************************************************************************************/
BEGIN
    DECLARE @indexName sysname;
    DECLARE @sql nvarchar(2000);
    DECLARE indexCursor CURSOR FOR SELECT ind.name FROM sys.indexes ind 
    JOIN sys.tables t ON ind.object_id = t.object_id
    JOIN sys.schemas s on s.schema_id = t.schema_id
    WHERE t.name = @TableName AND s.name = 'dbo' AND ind.type_desc <> 'CLUSTERED'

    OPEN indexCursor
    FETCH NEXT FROM indexCursor INTO @indexName
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @sql = CONCAT('ALTER INDEX ',@indexName,' ON dbo.',@TableName,' ', @Action)
        EXEC sp_executesql @sql
        --print CONVERT(varchar(23), GETDATE(), 121) + ': ' + @Action + ' ' + @indexName
        FETCH NEXT FROM indexCursor INTO @indexName
    END
    CLOSE indexCursor
    DEALLOCATE indexCursor
END
GO
