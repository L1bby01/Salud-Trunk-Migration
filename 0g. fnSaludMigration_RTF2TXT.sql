
-- create the RTF-to-text function if it doesn't exist
IF OBJECT_ID (N'dbo.fnSaludMigration_RTF2TXT', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_RTF2TXT
GO

CREATE FUNCTION dbo.fnSaludMigration_RTF2TXT (
	@In VARCHAR(MAX))
RETURNS VARCHAR(MAX)
AS
BEGIN
	IF ISNULL(@In,'') = '' RETURN ''
	IF @In NOT LIKE '{\rtf%' RETURN @In
	DECLARE @Len INT
	DECLARE @Loc INT = 1
	DECLARE @Char CHAR(1) = ''
	DECLARE @PrevChar CHAR(1) = ''
	DECLARE @NextChar CHAR(1) = ''
	DECLARE @InMarkup INT = 0
	DECLARE @InBrackets INT = -1
	DECLARE @Out VARCHAR(MAX) = ''

	SET @Len = LEN(@In)
	WHILE @Loc < @Len BEGIN
		SET @PrevChar = @Char
		SET @Char = SUBSTRING(@In, @Loc, 1)
		IF @Loc < @Len SET @NextChar = SUBSTRING(@In, @Loc + 1, 1) ELSE SET @NextChar = ''
		SET @Loc = @Loc + 1
		IF @Char = '{' AND @PrevChar != '\' BEGIN
			SET @InBrackets = @InBrackets + 1
			CONTINUE
		END
		IF @Char = '}' AND @PrevChar != '\' BEGIN
			SET @InBrackets = @InBrackets - 1
			CONTINUE
		END
		IF @Char = '\' AND @PrevChar != '\' AND @NextChar NOT IN ('\','{','}','~','-','_') BEGIN
			SET @InMarkup = 1
			CONTINUE
		END
		IF @Char = ' ' OR @Char = CHAR(13) BEGIN
			SET @InMarkup = 0
		END
		IF @InMarkup > 0 OR @InBrackets > 0 CONTINUE
		
		SET @Out = @Out + @Char
	END

	SET @Out = REPLACE(@Out, '\\', '\')
	SET @Out = REPLACE(@Out, '\{', '{')
	SET @Out = REPLACE(@Out, '\}', '}')
	SET @Out = REPLACE(@Out, '\~', ' ')
	SET @Out = REPLACE(@Out, '\-', '-')
	SET @Out = REPLACE(@Out, '\_', '-')

	WHILE ASCII(@Out) < 33
	BEGIN
		SET @Out = SUBSTRING(@Out,2,LEN(@Out))
	END

	SET @Out = REVERSE(@Out)

	WHILE ASCII(@Out) < 33
	BEGIN
		SET @Out = SUBSTRING(@Out,2,LEN(@Out))
	END

	SET @Out = REVERSE(@Out)

	RETURN LTRIM(RTRIM(@Out))
END
GO
