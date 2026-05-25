-- must drop the function that references the user table before dropping and re-defining
-- the user table
IF OBJECT_ID (N'dbo.fnSaludMigration_GetToothText', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_GetToothText
GO

/*	Given a pipe-delimited list of tooth numbers in any order, return then in standard tooth
	notation. See below for examples/unit tests
*/
CREATE FUNCTION dbo.fnSaludMigration_GetToothText (
	@delimitedToothNumbers VARCHAR(150))
RETURNS NVARCHAR(256)
AS
BEGIN
	DECLARE @toothNumbers TABLE (ToothNumber int)

	-- break the pipe delimited list down into a set of integers
	INSERT INTO @toothNumbers
		SELECT CAST(Split.a.value('.', 'VARCHAR(150)') AS INT) AS number_value
			FROM (
				SELECT CAST('<X>' + REPLACE(@delimitedToothNumbers, '|', '</X><X>') + '</X>' AS XML) AS String
				) AS A 
			CROSS APPLY String.nodes('/X') AS Split(a)
			WHERE Split.a.value('.', 'VARCHAR(150)') != ''

	IF (SELECT COUNT(1) FROM @toothNumbers) = 0
		RETURN ''

	DECLARE @toothText NVARCHAR(256) = '';

	WITH NumberedRows AS (
		SELECT 
			ToothNumber,
			ROW_NUMBER() OVER (ORDER BY ToothNumber) AS RowNum
		FROM @toothNumbers
	),
	GroupedRanges AS (
		SELECT 
			ToothNumber,
			RowNum,
			ToothNumber - RowNum AS GroupId	-- when tooth numbers are consecutive, they will have the same group id
		FROM NumberedRows
	),
	RangeGroups AS (
		SELECT 
			GroupId,
			MIN(ToothNumber) AS RangeStart,
			MAX(ToothNumber) AS RangeEnd,
			COUNT(*) AS RangeCount
		FROM GroupedRanges
		GROUP BY GroupId
	),
	FormattedRanges AS (
		SELECT 
			GroupId,
			CASE 
				WHEN RangeCount = 1 THEN CAST(RangeStart AS VARCHAR(10))
				WHEN RangeCount = 2 THEN CAST(RangeStart AS VARCHAR(10)) + '-' + CAST(RangeEnd AS VARCHAR(10))
				ELSE CAST(RangeStart AS VARCHAR(10)) + '-' + CAST(RangeEnd AS VARCHAR(10))
			END AS FormattedRange
		FROM RangeGroups
	)
	SELECT @toothText = STUFF((SELECT ',' + FormattedRange FROM FormattedRanges ORDER BY GroupId FOR XML PATH('')), 1, 1, '');

	RETURN @toothText
END
GO

/*
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('') = '' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText (NULL) = '' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11') = '11' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|12') = '11-12' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|12|13') = '11-13' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|12|14') = '11-12,14' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|14|15') = '11,14-15' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|14|15|21|22') = '11,14-15,21-22' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|14|15|18|21|22') = '11,14-15,18,21-22' THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothText ('11|13|12|14|28|24|26|25|27') = '11-14,24-28' THEN 'Pass' ELSE 'Fail' END
*/
