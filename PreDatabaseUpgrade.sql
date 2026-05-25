/*-------------- SiteID --------------*/
IF (NOT EXISTS (SELECT * 
                 FROM INFORMATION_SCHEMA.TABLES 
                 WHERE TABLE_SCHEMA = 'dbo' 
                 AND  TABLE_NAME = 'SiteID'))
BEGIN
	CREATE TABLE [dbo].[SITEID](
		[lSiteID] [numeric](10, 0) NOT NULL,
	 CONSTRAINT [PK_SITEID] PRIMARY KEY CLUSTERED 
	(
		[lSiteID] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
	) ON [PRIMARY]

	INSERT [dbo].[SITEID] ([lSiteID]) VALUES (CAST(0 AS Numeric(10, 0)))
	ALTER TABLE [dbo].[SITEID] ADD  DEFAULT ((0)) FOR [lSiteID]
END

IF  EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[dbo].[fnSpark_GetSiteID]') AND type in (N'FN', N'IF', N'TF', N'FS', N'FT'))
DROP FUNCTION [dbo].[fnSpark_GetSiteID]
GO

CREATE  FUNCTION [dbo].[fnSpark_GetSiteID] ()
RETURNS integer
AS
BEGIN
	return ISNULL((SELECT TOP 1 lSiteID from SiteID WITH (NOLOCK)),0);
END
GO

IF  EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[dbo].[spSpark_GetNextRecordNum ]') AND type in (N'P', N'PC'))
DROP PROCEDURE [dbo].[spSpark_GetNextRecordNum ]
GO 

CREATE procedure [dbo].spSpark_GetNextRecordNum 
(
	@tableName as varchar(25),
	@RecordNum as varchar(25) OUTPUT
)
AS
BEGIN

	declare @newRecordID as numeric(10,0);
	declare @siteID as numeric(10,0);
	declare @TableID as int;

	set NOCOUNT ON;
	
	set @siteID = dbo.fnSpark_GetSiteID();
	select top (1) @TableID = fileID from fileinfo WITH(NOLOCK) where filename = @tableName and lSiteID = @siteID;                                                                
                                                                                   	                                           	                                                                                  
	update fileinfo set                                                            
	 @newRecordID = coalesce(NextRecordNum,0) + 1,                                  
	 NextRecordNum = coalesce(NextRecordNum,0) + 1                             
	 where FileName = @tableName and lSiteID = @siteID;                    
	                                                                                   
	if (@@ROWCOUNT = 0)                                                                
		begin /* No record found in table */                                              
			declare @maxRid as numeric(10,0);
			declare @res as nvarchar(25);
			declare @sql as nvarchar(500);
			declare @ParmDefinition as nvarchar(100);                                                            
			SET @ParmDefinition = N'@res nvarchar(25) OUTPUT';                                                
			set @sql = N'SELECT @res = max(RecordNum) from ' + @tableName + ' WHERE SITEID = ' + STR(@siteID);
			EXEC sp_executesql @sql,@ParmDefinition,@res = @RecordNum OUTPUT;                                 
			set @maxRid = COALESCE(CAST(SUBSTRING(@RecordNum,1,10) AS INT),0); 
			set @TableID = COALESCE(CAST(SUBSTRING(@RecordNum,12,5) AS INT),0);                                  
			  insert into fileinfo                                                        
			  (FileName,lSiteID,UpdateCount,NextRecordNum,FileID) values   
			  (@tableName,@siteID,1,@maxRid+2,@TableID);                                  
			  set @newRecordID = @maxRid +1;                                                
		end                                                                               
	                                                                                   
	set NOCOUNT OFF;

	SET @RecordNum =         (right(replicate('0',10) + CAST(@newRecordID AS NVARCHAR(30)),10)) 
								+ ':' + (right(replicate('0', 5) + CAST(@TableID AS NVARCHAR(30)),5)) 
								+ ':' + (right(replicate('0', 5) + CAST(@siteID AS NVARCHAR(30)),5));

END
GO


/*-------------- FILEINFO --------------*/
IF (NOT EXISTS (SELECT * 
                 FROM INFORMATION_SCHEMA.TABLES 
                 WHERE TABLE_SCHEMA = 'dbo' 
                 AND  TABLE_NAME = 'FILEINFO'))
BEGIN
	CREATE TABLE [dbo].[FILEINFO](
		[FileName] [varchar](21) NOT NULL,
		[lSiteID] [numeric](18, 0) NOT NULL,
		[UpdateCount] [numeric](18, 0) NOT NULL,
		[NextRecordNum] [numeric](18, 0) NOT NULL,
		[FileID] [int] NULL,
	 CONSTRAINT [PK_FILEINFO] PRIMARY KEY CLUSTERED 
	(
		[FileName] ASC,
		[lSiteID] ASC
	)WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, IGNORE_DUP_KEY = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
	) ON [PRIMARY]

	ALTER TABLE [dbo].[FILEINFO] ADD  DEFAULT ((0)) FOR [lSiteID]
	ALTER TABLE [dbo].[FILEINFO] ADD  DEFAULT ((1)) FOR [UpdateCount]
	ALTER TABLE [dbo].[FILEINFO] ADD  DEFAULT ((0)) FOR [NextRecordNum]
END
GO

IF NOT EXISTS (SELECT 1 FROM SYS.OBJECTS WHERE OBJECT_ID = OBJECT_ID(N'dbo.MigrationConfigurationItemsTempStore') AND TYPE = N'U')
BEGIN
	CREATE TABLE MigrationConfigurationItemsTempStore
	(
		TimeZone NVARCHAR(1024),
		ShortDateTimePattern NVARCHAR(1024),
		DefaultLanguage NVARCHAR(64),
        BuccalFacialRule NVARCHAR(100),
        PalatalLingualRule NVARCHAR(100),
		ToothNotation NVARCHAR(100),
		ExpandSingleSurfaces BIT,
		AssumePocketDepthIsZero NVARCHAR(1024),
		AssumeRecessionIsZero NVARCHAR(1024)
	)
END
GO

-- change the compatibility level for the source database
DECLARE @sql NVARCHAR(MAX) =
    N'ALTER DATABASE ' + QUOTENAME(DB_NAME()) + N' SET COMPATIBILITY_LEVEL = 140;';
EXEC sp_executesql @sql;
