IF OBJECT_ID (N'dbo.fnSaludMigration_GetMouthArea', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_GetMouthArea
GO

CREATE FUNCTION dbo.fnSaludMigration_GetMouthArea (
    @pAreaCode VARCHAR(10),
    @pNotationSystem INT = -1)
RETURNS VARCHAR(10) 
AS  
BEGIN 
    DECLARE @DisplayCode VARCHAR(10), @intNotationSystem INT, @ReturnValue INT

    IF @pNotationSystem = -1 
        SET @intNotationSystem = (SELECT [Value] FROM dbo.DHSSYS_PARAMETERS WHERE [CODE] = 'TOOTHNOTATION' AND [GROUP_CODE] = 'CHARTING')
    ELSE
        SET @intNotationSystem = @pNotationSystem
               
    IF SUBSTRING(@pAreaCode, 1, 1) = 'X'
        SELECT @DisplayCode = CASE WHEN @intNotationSystem = 0 THEN m.SN_ISOFDI
                                   WHEN @intNotationSystem = 1 THEN m.SN_ADANATIONAL
                                   WHEN @intNotationSystem = 2 THEN m.SN_ZSIGMONDY END
        FROM dbo.DHS_MOUTH_AREAS m
        WHERE m.SUPNUM_CODE = @pAreaCode
    ELSE 
        SELECT @DisplayCode = CASE WHEN @intNotationSystem = 0 THEN m.N_ISOFDI
                                   WHEN @intNotationSystem = 1 THEN m.N_ADANATIONAL
                                   WHEN @intNotationSystem = 2 THEN m.N_ZSIGMONDY END
        FROM dbo.DHS_MOUTH_AREAS m
        WHERE m.code = @pAreaCode
			OR m.code =  'T' + @pAreaCode
         
    IF @DisplayCode = '' 
        SET @DisplayCode = NULL
        
    RETURN @DisplayCode
END
GO
