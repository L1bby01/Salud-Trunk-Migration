IF OBJECT_ID (N'dbo.fnSaludMigration_GetMouthAreaSurface', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_GetMouthAreaSurface
GO

CREATE FUNCTION dbo.fnSaludMigration_GetMouthAreaSurface(@MouthArea VARCHAR(10), @Surface VARCHAR(20),
@ToothNotation varchar(100), @BuccalFacialRule  varchar(100), @PalatalLingualRule varchar(100))
RETURNS VARCHAR (20) 
AS BEGIN
	DECLARE @ToothNumber varchar(2) = replace(@moutharea,'X','')
	DECLARE @UpperArch bit = case when LEFT(@ToothNumber,1) in ('1','2')  then 1 else 0 end
	DECLARE @Anterior bit = case when RIGHT(@ToothNumber,1) in ('1','2','3') then 1 else 0 end

-- Ranks table variable used to sort surface tokens
	DECLARE @Ranks TABLE  (RankId INT IDENTITY(1,1) PRIMARY KEY, Letter VARCHAR(1))
	INSERT INTO @Ranks 
	VALUES
	('M'),('D'),('O'),('I'),('L'),('P'),('B'),('V'),('F')

	DECLARE @Str1 VARCHAR(24), @Surfaces VARCHAR(24), @SortedSurfaces VARCHAR(20) = NULL

-- Remove numeric surface tokens as the application does not support them
	SET @Str1 = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@Surface,'1',''),'2',''),'3',''),'4',''),'5',''),'6','')
	IF LEN(@Str1) > 0 
	BEGIN
-- Translate Salud Enterprise surface tokens to Salud/Origin surface tokens
		IF @Anterior = 0
		SET @Str1 = REPLACE(REPLACE(REPLACE(REPLACE(@Str1,'FR','O'),'RF','O'),'R','O'),'F','O,')
-- Anterior teeth incisal surface
		ELSE SET @Str1 = REPLACE(REPLACE(REPLACE(REPLACE(@Str1,'FR','I'),'RF','I'),'R','I'),'F','I')

-- Depending on Palatal-Lingual rule, replace Lingual with Palatal if in quads 1 or 2 
		IF @PalatalLingualRule <> 'Lingual (All)' and @UpperArch = 1
			SET @Str1 = REPLACE(@Str1,'L','P')
-- Buccal/Facial rule
		IF @BuccalFacialRule = 'Facial (All)' or 
					@BuccalFacialRule = 'Buccal (Posterior) - Facial (Anterior)' and @Anterior = 1
			SET @Str1 = REPLACE(REPLACE(@Str1,'V','F'),'B','F')
		ELSE IF @BuccalFacialRule = 'Buccal (All)' or 
					@BuccalFacialRule = 'Buccal (Posterior) - Facial (Anterior)' and @Anterior = 0
			SET @Str1 = REPLACE(REPLACE(@Str1,'V','B'),'F','B')
		ELSE IF @BuccalFacialRule = 'Vestibular (All)'
			SET @Str1 = REPLACE(REPLACE(@Str1,'B','V'),'F','V')

-- Comma-delimit the string for sorting and removing duplicate tokens
		SET @Surfaces = LEFT(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(@Str1,'M','M,'),'O','O,'),'D','D,'),'L','L,'),'B','B,'),'P','P,'),'I','I,'),'V','V,'),'F','F,'),
			len(@Str1) *2 -1)

 -- Remove duplicates, sort and remove delimiters
		SELECT  @SortedSurfaces = ISNULL(@SortedSurfaces, '')  + Item
		FROM  dbo.fnSpark_BreakUpCSVList(@Surfaces) i
		JOIN @Ranks r ON i.Item = r.Letter
		GROUP BY Item, r.RankId
		ORDER BY r.RankId

-- MDO/MDI must be replaced by MOD/MID if multi-Surface
		SET @SortedSurfaces = REPLACE(REPLACE(@SortedSurfaces,'MDO','MOD'),'MDI','MID')
	END
	RETURN @SortedSurfaces
END
-- Testing
--select dbo.fnSaludMigration_GetMouthAreaSurface('12','MV', 'FDI', 'Buccal (All)', 'Palatal (Upper) - Lingual (Lower)')
--select dbo.fnSaludMigration_GetMouthAreaSurface('23','DLMRFV', 'FDI', 'Facial (All)', 'Palatal (Upper) - Lingual (Lower)')
--select dbo.fnSaludMigration_GetMouthAreaSurface('44','DFMRV')
--select dbo.fnSaludMigration_GetMouthAreaSurface('16','1VMLRD')
--select dbo.fnSaludMigration_GetMouthAreaSurface('46','D1L')
--select dbo.fnSaludMigration_GetMouthAreaSurface('41','FRLMD')
--select dbo.fnSaludMigration_GetMouthAreaSurface('44','1VMLRD')
--select dbo.fnSaludMigration_GetMouthAreaSurface('38','1')
--select dbo.fnSaludMigration_GetMouthAreaSurface('34', 'F')
--select dbo.fnSaludMigration_GetMouthAreaSurface('22','DLMRFVF123456', 'FDI', 'Buccal (Posterior) - Facial (Anterior)', 'Lingual (All)')
--select dbo.fnSaludMigration_GetMouthAreaSurface('35','DMDOMDLB')
--select dbo.fnSaludMigration_GetMouthAreaSurface('25','DDD')
GO