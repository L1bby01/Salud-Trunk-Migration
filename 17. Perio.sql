--Titanium Authorised Sql140
-- Perio

/*

 PerioThresholdScale     PerioPrognosisScale     PerioMobilityScale     PerioFurcationScale
  [PerioThresholdId]      [PerioPrognosisId]      [PerioMobilityId]      [PerioFurcationId]
         ^                       ^                       ^                       ^
         |                       |                       |                       |
         v                       v                       v                       v
   PerioThreshold          PerioPrognosis           PerioMobility          PerioFurcation           PerioChartMeasurement              PerioChart
        [Id]                    [Id]                    [Id]                    [Id]         [ScaleEntityId] [Id] [PerioChartId]          [Id]
         ^                       ^                       ^                       ^                  ^         ^         ^                  ^
         |                       |                       |                       |                  |         |         |                  |
         |                       |                       |                       -------------------|         |         -------------------|
         |                       |                       |                                          |         |                            |
         |                       |                       -------------------------------------------|         |                            |
         |                       |                                                                  |         |                            |
         |                       -------------------------------------------------------------------|         |                            |
         |                                                                                          |         |                            |
         --------------------------------------------------------------------------------------------         |                            |
                                                                                                              |                            |
                                                                                                              |                            |
                                                                                                              |                            v
         PerioPatientChartTooth                                              PerioPatientChartData            v                    PerioPatientChart
       [PerioPatientChartId] [Id]              [PerioPatientChartToothId] [Id] [PerioPatientChartId] [PerioChartMeasurementId]    [Id]  [PerioChartId]
                ^             ^                             ^              ^             ^                                         ^
                |             |                             |              |             |                                         |
                |             -------------------------------              |             -------------------------------------------
                |                                                          |
                ------------------------------------------------------------



  DHS_PERIO_MEASURE_TYPES        DHS_PERIO_CHARTING_MEASURES       DHS_CHARTING_SUMMARY       DHS_PERIO_CHARTING
           [CODE]             [PERIO_MEASURE_CODE]  [CHART_REF]         [CHART_REF]       [CHART_REF]  [EPISODE_REF]
             ^                          ^                ^                   ^                 ^
             |                          |                |                   |                 |
             ----------------------------                ---------------------------------------

*/


IF COL_LENGTH('dbo.PerioPatientChart', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PerioPatientChart ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PerioPatientChart WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PerioPatientChartTooth', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PerioPatientChartTooth ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.PerioPatientChartTooth WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PerioPatientChartData', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.PerioPatientChartData ADD [MigrationSource1Id] VARCHAR(12) DEFAULT NULL END
IF COL_LENGTH('dbo.PerioPatientChartData', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PerioPatientChartData ADD [MigrationSource2Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.PerioPatientChartData', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.PerioPatientChartData ADD [MigrationSource3Id] UNIQUEIDENTIFIER DEFAULT NULL END
IF COL_LENGTH('dbo.PerioPatientChartData', 'MigrationSource4Id') IS NULL BEGIN ALTER TABLE dbo.PerioPatientChartData ADD [MigrationSource4Id] UNIQUEIDENTIFIER DEFAULT NULL END
GO
DELETE FROM dbo.PerioPatientChartData
	WHERE [MigrationSource1Id] IS NOT NULL OR [MigrationSource2Id] IS NOT NULL
		OR [MigrationSource3Id] IS NOT NULL OR [MigrationSource4Id] IS NOT NULL
GO

----------------------------------------------------------------------------------------------------------

IF OBJECT_ID (N'dbo.fnSaludMigration_GetToothNumberFromUniversal', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_GetToothNumberFromUniversal
GO

/*
	Convert an American ADA (UNS) tooth number to a FDI tooth number, permanent teeth only
	see https://en.wikipedia.org/wiki/FDI_World_Dental_Federation_notation#/media/File:Comparison_of_dental_notations.svg
*/
CREATE FUNCTION dbo.fnSaludMigration_GetToothNumberFromUniversal (@toothNumberUNS INT)
	RETURNS INT
AS
BEGIN
	IF @toothNumberUNS BETWEEN 1 AND 8
		RETURN 18 + 1 - @toothNumberUNS
	IF @toothNumberUNS BETWEEN 9 AND 16
		RETURN 12 + @toothNumberUNS
	IF @toothNumberUNS BETWEEN 17 AND 24
		RETURN 38 + 17 - @toothNumberUNS
	IF @toothNumberUNS BETWEEN 25 AND 32
		RETURN 16 + @toothNumberUNS

	RETURN NULL
END
GO

/*
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(1) = 18 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(5) = 14 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(8) = 11 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(9) = 21 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(16) = 28 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(17) = 38 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(24) = 31 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(25) = 41 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(32) = 48 THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(33) IS NULL THEN 'Pass' ELSE 'Fail' END
SELECT CASE WHEN dbo.fnSaludMigration_GetToothNumberFromUniversal(0) IS NULL THEN 'Pass' ELSE 'Fail' END
*/

----------------------------------------------------------------------------------------------------------

IF OBJECT_ID (N'dbo.fnSaludMigration_GetSite', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_GetSite
GO

/*
	Given a tooth number (FDI notation) and a group (1-6), determine the patient perio chart data site.
*/
CREATE FUNCTION dbo.fnSaludMigration_GetSite (@toothNumberFDI INT, @measureCode VARCHAR(6), @fourPointCodesList VARCHAR(100), @group INT)
	RETURNS INT
AS
BEGIN
	DECLARE @upperArch AS BIT = CASE WHEN (@toothNumberFDI BETWEEN 11 AND 18) OR (@toothNumberFDI BETWEEN 21 AND 28) THEN 1 ELSE 0 END
	DECLARE @lowerArch AS BIT = CASE WHEN (@toothNumberFDI BETWEEN 31 AND 38) OR (@toothNumberFDI BETWEEN 41 AND 48) THEN 1 ELSE 0 END

	IF EXISTS (SELECT 1 FROM STRING_SPLIT(@fourPointCodesList, ',') WHERE value = @measureCode)
	BEGIN
		IF @group = 2 RETURN 0 -- buccal
		IF @group = 4 AND @upperArch = 1 RETURN 3 -- palatal
		IF @group = 4 AND @lowerArch = 1 RETURN 6 -- lingual
		DECLARE @leftQuad AS BIT = CASE WHEN CHARINDEX(LEFT(@toothNumberFDI, 1), '2367') > 0 THEN 1 ELSE 0 END
		DECLARE @rightQuad AS BIT = CASE WHEN CHARINDEX(LEFT(@toothNumberFDI, 1), '1458') > 0 THEN 1 ELSE 0 END
		IF @group = 1 AND @rightQuad = 1 RETURN 10 -- disto
		IF @group = 1 AND @leftQuad = 1 RETURN 9 -- mesio
		IF @group = 3 AND @rightQuad = 1 RETURN 9 -- mesio
		IF @group = 3 AND @leftQuad = 1 RETURN 10 -- disto
	END
	ELSE
	BEGIN
		IF @group = 1 RETURN 1 -- distobuccal
		IF @group = 2 RETURN 0 -- buccal
		IF @group = 3 RETURN 2 -- mesiobuccal
		IF @group = 4 AND @upperArch = 1 RETURN 5 -- mesiopalatal
		IF @group = 4 AND @lowerArch = 1 RETURN 8 -- mesiolingual
		IF @group = 5 AND @upperArch = 1 RETURN 3 -- palatal
		IF @group = 5 AND @lowerArch = 1 RETURN 6 -- lingual
		IF @group = 6 AND @upperArch = 1 RETURN 4 -- distopalatal
		IF @group = 6 AND @lowerArch = 1 RETURN 7 -- distolingual
	END

	RETURN NULL
END
GO

----------------------------------------------------------------------------------------------------------

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

-- get the active perio chart with the name that specifically indicates it is used for migrations. If that
-- doesn't exist, get the most recently created active perio chart
DECLARE @perioChartId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChart WHERE [Description] = 'Perio Migration Chart' AND [Deleted] = 0)
IF @perioChartId IS NULL
	SET @perioChartId = (SELECT TOP 1 [Id] FROM dbo.PerioChart WHERE [Deleted] = 0 ORDER BY [CreatedDate] DESC)

DECLARE @bleedingMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 1 AND [PerioChartId] = @perioChartId)
DECLARE @furcationMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 2 AND [PerioChartId] = @perioChartId)
DECLARE @mobilityMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 3 AND [PerioChartId] = @perioChartId)
DECLARE @pocketMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 4 AND [PerioChartId] = @perioChartId)
DECLARE @recessionMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 6 AND [PerioChartId] = @perioChartId)
DECLARE @suppurationMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 7 AND [PerioChartId] = @perioChartId)
DECLARE @plaqueMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 8 AND [PerioChartId] = @perioChartId)
DECLARE @fourPointBleedingMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 9 AND [PerioChartId] = @perioChartId)
DECLARE @fourPointPlaqueMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 10 AND [PerioChartId] = @perioChartId)


-- determine whether to use four-point plaque or six-point plaque, based on the most
-- recent plaque measurement records
DECLARE @sixPointPlaqueMeasurementCount AS INT

;WITH mostRecentPlaqueMeasurements AS (
    SELECT TOP 100 [MEASURE_VALUES]
		FROM dbo.DHS_PERIO_CHARTING_MEASURES
		WHERE LEN([MEASURE_VALUES]) > 0 AND [PERIO_MEASURE_CODE] = 'PLAQUE'
		ORDER BY [DATE_INSERTED] DESC
	)
	SELECT @sixPointPlaqueMeasurementCount = COUNT(1)
		FROM mostRecentPlaqueMeasurements
		WHERE RIGHT(REPLACE(REPLACE(REPLACE([MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0'), 6) <> '000000'

-- use six-point if there is any six-point data in the recent results (this works for Cardiff and Montreal,
-- which are four-point and six-point respectively, but the former has a small number of older six-point
-- plaque measurements)
DECLARE @useSixPointPlaque AS BIT = CONVERT(BIT, @sixPointPlaqueMeasurementCount)


-- determine whether to use four-point bleeding or six-point bleeding, based on the most
-- recent bleeding measurement records
DECLARE @sixPointBleedingMeasurementCount AS INT

;WITH mostRecentBleedingMeasurements AS (
    SELECT TOP 100 [MEASURE_VALUES]
		FROM dbo.DHS_PERIO_CHARTING_MEASURES
		WHERE LEN([MEASURE_VALUES]) > 0 AND [PERIO_MEASURE_CODE] = 'GING'
		ORDER BY [DATE_INSERTED] DESC
	)
	SELECT @sixPointBleedingMeasurementCount = COUNT(1)
		FROM mostRecentBleedingMeasurements
		WHERE RIGHT(REPLACE(REPLACE(REPLACE([MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0'), 6) <> '000000'

-- use six-point if there is any six-point data in the recent results (this works for Cardiff and Montreal,
-- which are four-point and six-point respectively, but the former has a small number of older six-point
-- bleeding measurements)
DECLARE @useSixPointBleeding AS BIT = CONVERT(BIT, @sixPointBleedingMeasurementCount)


-- make a table of all the measurement codes that use four points
DECLARE @fourPointCodes TABLE (code VARCHAR(6))
IF @useSixPointPlaque = 0
	INSERT INTO @fourPointCodes VALUES ('PLAQUE')
IF @useSixPointBleeding = 0
	INSERT INTO @fourPointCodes VALUES ('GING')
DECLARE @fourPointCodesList AS VARCHAR(100)
SELECT @fourPointCodesList = STUFF((
        SELECT ',' + code
        FROM @fourPointCodes
        FOR XML PATH(''), TYPE
    ).value('.', 'VARCHAR(MAX)'), 1, 1, '')

-- a temp table to identify charts that will have valid measurement data
CREATE TABLE #ValidChartRefs (
	ChartRef VARCHAR(10) COLLATE DATABASE_DEFAULT PRIMARY KEY
)

-- insert chart refs that have valid perio charting data (mobility/furcation)
INSERT INTO #ValidChartRefs (ChartRef)
	SELECT DISTINCT pc.[CHART_REF]
	FROM dbo.DHS_PERIO_CHARTING pc
	WHERE ((pc.[MOBILITY] IS NOT NULL AND pc.[MOBILITY] <> '')
		OR (pc.[FURCATION_A] IS NOT NULL AND pc.[FURCATION_A] <> '')
		OR (pc.[FURCATION_B] IS NOT NULL AND pc.[FURCATION_B] <> '')
		OR (pc.[FURCATION_C] IS NOT NULL AND pc.[FURCATION_C] <> '')
		OR (pc.[FURCATION_D] IS NOT NULL AND pc.[FURCATION_D] <> ''))
		AND TRY_CAST(pc.[TOOTH_NO] AS INT) BETWEEN 0 AND 32

-- insert chart refs that have valid perio measurement data
INSERT INTO #ValidChartRefs (ChartRef)
	SELECT DISTINCT pm.[CHART_REF]
	FROM dbo.DHS_PERIO_CHARTING_MEASURES pm
	WHERE pm.[TOOTH_NO] NOT LIKE 'X%'
		AND TRY_CAST(pm.[TOOTH_NO] AS INT) BETWEEN 0 AND 32
		AND REPLACE(REPLACE(REPLACE(pm.[MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0') <> '000000000000000000'
		AND LEN(REPLACE(REPLACE(REPLACE(pm.[MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0')) >= 18
		AND pm.[PERIO_MEASURE_CODE] <> 'MUCOSA'
		AND pm.[PERIO_MEASURE_CODE] <> 'PAL' -- attachment loss not migrated because values appear to be wrong
		AND pm.[DATE_REMOVED] IS NULL
		AND NOT EXISTS (SELECT 1 FROM #ValidChartRefs WHERE [ChartRef] COLLATE DATABASE_DEFAULT = pm.[CHART_REF])

CREATE TABLE #ChartSummaries (
	PatientId VARCHAR(25) COLLATE DATABASE_DEFAULT,
	ChartDate DATE,
	ChartTime TIME,
	ProviderId VARCHAR(10) COLLATE DATABASE_DEFAULT,
	Notes VARCHAR(MAX) COLLATE DATABASE_DEFAULT,
	EpisodeId UNIQUEIDENTIFIER,
	AuthorisedBy VARCHAR(10) COLLATE DATABASE_DEFAULT,
	ChartRef VARCHAR(10) COLLATE DATABASE_DEFAULT,
	PerioPatientChartId UNIQUEIDENTIFIER,
	ChartDateTime DATETIME2,
	CreatedDateTimeOffset DATETIMEOFFSET
)

CREATE TABLE #AllTeeth (
	PerioPatientChartId UNIQUEIDENTIFIER,
	ChartRef VARCHAR(10) COLLATE DATABASE_DEFAULT,
	ToothNumber INT,
	PerioPatientChartToothId UNIQUEIDENTIFIER
)

-- Create a lookup table for tooth number conversions to reduce function calls
CREATE TABLE #ToothConversions (
	ToothNumberUNS INT PRIMARY KEY,
	ToothNumberFDI INT
)

INSERT INTO #ToothConversions (ToothNumberUNS, ToothNumberFDI)
	SELECT 
		t.ToothNumberUNS,
		dbo.fnSaludMigration_GetToothNumberFromUniversal(t.ToothNumberUNS) AS ToothNumberFDI
	FROM (
		VALUES (1), (2), (3), (4), (5), (6), (7), (8), (9), (10), (11), (12), (13), (14), (15), (16),
		       (17), (18), (19), (20), (21), (22), (23), (24), (25), (26), (27), (28), (29), (30), (31), (32)
	) t(ToothNumberUNS)

INSERT INTO #ChartSummaries
	SELECT 
		tPatient.[RecordNum] AS PatientId,
		CAST([DATE_STAMP] AS DATE) AS ChartDate,
		CAST([TIME_STAMP] AS TIME) AS ChartTime,
		[STAFF_CODE] AS ProviderId,
		[NOTES] AS Notes,
		tEpisode.[Id] AS EpisodeId,
		[AUTHORISED_BY] AS AuthorisedBy,
		[CHART_REF] AS ChartRef,
		NEWID() AS PerioPatientChartId,
		DATETIME2FROMPARTS(
			YEAR(CAST([DATE_STAMP] AS DATE)), 
			MONTH(CAST([DATE_STAMP] AS DATE)), 
			DAY(CAST([DATE_STAMP] AS DATE)),
			DATEPART(HOUR, CAST([TIME_STAMP] AS TIME)), 
			DATEPART(MINUTE, CAST([TIME_STAMP] AS TIME)), 
			DATEPART(SECOND, CAST([TIME_STAMP] AS TIME)), 
			0, 3
		) AS ChartDateTime,
		NULL AS CreatedDateTimeOffset
	FROM dbo.DHS_CHARTING_SUMMARY AS sChartSummary
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sChartSummary.[HOSPITAL_NO]
	INNER JOIN dbo.Episode AS tEpisode ON sChartSummary.[EPISODE_REF] = LEFT(tEpisode.[EpisodeNumber], 10) COLLATE DATABASE_DEFAULT
	INNER JOIN #ValidChartRefs vcr ON vcr.[ChartRef] COLLATE DATABASE_DEFAULT = sChartSummary.[CHART_REF]  -- only include valid charts
	WHERE [CHART_TYPE] IN ('PERIO', 'PER-S')

UPDATE #ChartSummaries 
	SET CreatedDateTimeOffset = Tzdb.ConvertZone(ChartDateTime, @timezone, @timezone, 1, 1)

INSERT INTO #AllTeeth (PerioPatientChartId, ChartRef, ToothNumber, PerioPatientChartToothId)
	SELECT 
		cs.PerioPatientChartId,
		cs.ChartRef,
		t.ToothNumber,
		NEWID() AS PerioPatientChartToothId
	FROM #ChartSummaries cs
	CROSS JOIN (
		VALUES (18), (17), (16), (15), (14), (13), (12), (11),
			   (21), (22), (23), (24), (25), (26), (27), (28),
			   (38), (37), (36), (35), (34), (33), (32), (31),
			   (41), (42), (43), (44), (45), (46), (47), (48)
	) t(ToothNumber)

;WITH PerioMobilityData AS (
	SELECT 
		cs.[PerioPatientChartId],
		cs.[ProviderId],
		at.[PerioPatientChartToothId],
		tc.[ToothNumberFDI],
		0 /* ePerioSite.Buccal */ AS PerioSite,
		CAST(pc.[MOBILITY] AS INT) AS PerioValue,
		@mobilityMeasurementId AS PerioChartMeasurementId,
		cs.[ChartRef] COLLATE DATABASE_DEFAULT + CAST(pc.[TOOTH_NO] AS VARCHAR(2)) AS Salud1Id,
		NULL AS Salud2Id
	FROM #ChartSummaries cs
	INNER JOIN dbo.DHS_PERIO_CHARTING pc ON pc.[CHART_REF] = cs.[ChartRef] COLLATE DATABASE_DEFAULT
	INNER JOIN #ToothConversions tc ON tc.[ToothNumberUNS] = CAST(pc.[TOOTH_NO] AS INT)
	INNER JOIN #AllTeeth at ON at.[ChartRef] = cs.[ChartRef] AND at.[ToothNumber] = tc.[ToothNumberFDI]
	WHERE pc.[MOBILITY] IS NOT NULL AND CAST(pc.[MOBILITY] AS INT) IS NOT NULL
		AND pc.[TOOTH_NO] NOT LIKE 'X%'
),
PerioFurcationDataA AS (
	SELECT 
		cs.[PerioPatientChartId],
		cs.[ProviderId],
		at.[PerioPatientChartToothId],
		tc.[ToothNumberFDI],
		5 /* ePerioSite.MesioPalatal */ AS PerioSite,
		CAST(pc.[FURCATION_A] AS INT) AS PerioValue,
		@furcationMeasurementId AS PerioChartMeasurementId,
		cs.[ChartRef] COLLATE DATABASE_DEFAULT + CAST(pc.[TOOTH_NO] AS VARCHAR(2)) AS Salud1Id,
		NULL AS Salud2Id
	FROM #ChartSummaries cs
	INNER JOIN dbo.DHS_PERIO_CHARTING pc ON pc.[CHART_REF] = cs.[ChartRef] COLLATE DATABASE_DEFAULT
	INNER JOIN #ToothConversions tc ON tc.[ToothNumberUNS] = CAST(pc.[TOOTH_NO] AS INT)
	INNER JOIN #AllTeeth at ON at.[ChartRef] = cs.[ChartRef] AND at.[ToothNumber] = tc.[ToothNumberFDI]
	WHERE pc.[FURCATION_A] IS NOT NULL AND pc.[FURCATION_A] <> ''
),
PerioFurcationDataB AS (
	SELECT 
		cs.[PerioPatientChartId],
		cs.[ProviderId],
		at.[PerioPatientChartToothId],
		tc.[ToothNumberFDI],
		4 /* ePerioSite.DistoPalatal */ AS PerioSite,
		CAST(pc.[FURCATION_B] AS INT) AS PerioValue,
		@furcationMeasurementId AS PerioChartMeasurementId,
		cs.[ChartRef] COLLATE DATABASE_DEFAULT + CAST(pc.[TOOTH_NO] AS VARCHAR(2)) AS Salud1Id,
		NULL AS Salud2Id
	FROM #ChartSummaries cs
	INNER JOIN dbo.DHS_PERIO_CHARTING pc ON pc.[CHART_REF] = cs.[ChartRef] COLLATE DATABASE_DEFAULT
	INNER JOIN #ToothConversions tc ON tc.[ToothNumberUNS] = CAST(pc.[TOOTH_NO] AS INT)
	INNER JOIN #AllTeeth at ON at.[ChartRef] = cs.[ChartRef] AND at.[ToothNumber] = tc.[ToothNumberFDI]
	WHERE pc.[FURCATION_B] IS NOT NULL AND pc.[FURCATION_B] <> ''
),
PerioFurcationDataC AS (
	SELECT 
		cs.[PerioPatientChartId],
		cs.[ProviderId],
		at.[PerioPatientChartToothId],
		tc.[ToothNumberFDI],
		6 /* ePerioSite.Lingual */ AS PerioSite,
		CAST(pc.[FURCATION_C] AS INT) AS PerioValue,
		@furcationMeasurementId AS PerioChartMeasurementId,
		cs.[ChartRef] COLLATE DATABASE_DEFAULT + CAST(pc.[TOOTH_NO] AS VARCHAR(2)) AS Salud1Id,
		NULL AS Salud2Id
	FROM #ChartSummaries cs
	INNER JOIN dbo.DHS_PERIO_CHARTING pc ON pc.[CHART_REF] = cs.[ChartRef] COLLATE DATABASE_DEFAULT
	INNER JOIN #ToothConversions tc ON tc.[ToothNumberUNS] = CAST(pc.[TOOTH_NO] AS INT)
	INNER JOIN #AllTeeth at ON at.[ChartRef] = cs.[ChartRef] AND at.[ToothNumber] = tc.[ToothNumberFDI]
	WHERE pc.[FURCATION_C] IS NOT NULL AND pc.[FURCATION_C] <> ''
),
PerioFurcationDataD AS (
	SELECT 
		cs.[PerioPatientChartId],
		cs.[ProviderId],
		at.[PerioPatientChartToothId],
		tc.[ToothNumberFDI],
		0 /* ePerioSite.Buccal */ AS PerioSite,
		CAST(pc.[FURCATION_D] AS INT) AS PerioValue,
		@furcationMeasurementId AS PerioChartMeasurementId,
		cs.[ChartRef] COLLATE DATABASE_DEFAULT + CAST(pc.[TOOTH_NO] AS VARCHAR(2)) AS Salud1Id,
		NULL AS Salud2Id
	FROM #ChartSummaries cs
	INNER JOIN dbo.DHS_PERIO_CHARTING pc ON pc.[CHART_REF] = cs.[ChartRef] COLLATE DATABASE_DEFAULT
	INNER JOIN #ToothConversions tc ON tc.ToothNumberUNS = CAST(pc.[TOOTH_NO] AS INT)
	INNER JOIN #AllTeeth at ON at.[ChartRef] = cs.[ChartRef] AND at.[ToothNumber] = tc.[ToothNumberFDI]
	WHERE pc.[FURCATION_D] IS NOT NULL AND pc.[FURCATION_D] <> ''
),
PerioMeasurementData AS (
	SELECT 
		cs.[PerioPatientChartId],
		cs.[ProviderId],
		at.[PerioPatientChartToothId],
		tc.[ToothNumberFDI],
		pm.[PERIO_MEASURE_CODE] AS MeasureCode,
		REPLACE(REPLACE(REPLACE(pm.[MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0') AS MeasureValues,
		pm.[PERIO_CHARTING_MEASURES_ID] AS Salud2Id,
		NULL AS Salud1Id
	FROM #ChartSummaries cs
	INNER JOIN dbo.DHS_PERIO_CHARTING_MEASURES pm ON pm.[CHART_REF] = cs.[ChartRef] COLLATE DATABASE_DEFAULT
	INNER JOIN #ToothConversions tc ON tc.[ToothNumberUNS] = CAST(pm.[TOOTH_NO] AS INT)
	INNER JOIN #AllTeeth at ON at.[ChartRef] = cs.[ChartRef] AND at.[ToothNumber] = tc.[ToothNumberFDI]
	WHERE pm.[TOOTH_NO] NOT LIKE 'X%'
		AND TRY_CAST(pm.[TOOTH_NO] AS INT) <= 32
		AND REPLACE(REPLACE(REPLACE(pm.[MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0') <> '000000000000000000'
		AND LEN(REPLACE(REPLACE(REPLACE(pm.[MEASURE_VALUES], ' ', '0'), '-', '0'), '.', '0')) >= 18
		AND pm.[PERIO_MEASURE_CODE] <> 'MUCOSA' -- mucosa not migrated because it requires a custom scale/measurement
		AND pm.[PERIO_MEASURE_CODE] <> 'PAL' -- attachment loss not migrated because values appear to be wrong
		AND pm.[DATE_REMOVED] IS NULL
),
ExpandedMeasurements AS (
	SELECT 
		PerioPatientChartId,
		ProviderId,
		PerioPatientChartToothId,
		ToothNumberFDI,
		MeasureCode,
		Salud2Id,
		Salud1Id,
		GroupNumber,
		GroupValue,
		dbo.fnSaludMigration_GetSite(ToothNumberFDI, MeasureCode, @fourPointCodesList, GroupNumber) AS PerioSite,
		CAST(LEFT(GroupValue, 2) AS INT) AS MeasurementValue,
		CAST(RIGHT(GroupValue, 1) AS INT) AS SuppurationBleeding
	FROM PerioMeasurementData
	CROSS APPLY (
		VALUES 
			(1, SUBSTRING(MeasureValues, 1, 3)),
			(2, SUBSTRING(MeasureValues, 4, 3)),
			(3, SUBSTRING(MeasureValues, 7, 3)),
			(4, SUBSTRING(MeasureValues, 10, 3)),
			(5, CASE WHEN NOT EXISTS (SELECT 1 FROM @fourPointCodes WHERE [code] = MeasureCode) THEN SUBSTRING(MeasureValues, 13, 3) END),
			(6, CASE WHEN NOT EXISTS (SELECT 1 FROM @fourPointCodes WHERE [code] = MeasureCode) THEN SUBSTRING(MeasureValues, 16, 3) END)
	) AS Groups(GroupNumber, GroupValue)
	WHERE GroupValue IS NOT NULL AND LEN(GroupValue) = 3 AND [GroupValue] <> '000'
),
AllMeasurementRecords AS (
	-- recession and pocket depth
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		MeasurementValue AS PerioValue,
		CASE 
			WHEN MeasureCode = 'MGI' THEN @recessionMeasurementId
			WHEN MeasureCode = 'PDEPTH' THEN @pocketMeasurementId
		END AS PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM ExpandedMeasurements
	WHERE PerioSite IS NOT NULL AND MeasureCode IN ('MGI', 'PDEPTH')

	UNION ALL

	-- plaque (four or six point)
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		1 AS PerioValue,
		CASE WHEN @useSixPointPlaque = 0 THEN @fourPointPlaqueMeasurementId ELSE @plaqueMeasurementId END AS PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM ExpandedMeasurements
	WHERE PerioSite IS NOT NULL AND MeasurementValue <> 0 AND MeasureCode = 'PLAQUE'

	UNION ALL

	-- bleeding (four or six point)
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		1 AS PerioValue,
		CASE WHEN @useSixPointBleeding = 0 THEN @fourPointBleedingMeasurementId ELSE @bleedingMeasurementId END AS PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM ExpandedMeasurements
	WHERE PerioSite IS NOT NULL AND MeasurementValue <> 0 AND MeasureCode = 'GING'
	
	UNION ALL

	-- mobility
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		PerioValue,
		PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM PerioMobilityData

	UNION ALL

	-- furcation A
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		PerioValue,
		PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM PerioFurcationDataA

	UNION ALL

	-- furcation B
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		PerioValue,
		PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM PerioFurcationDataB

	UNION ALL

	-- furcation C
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		PerioValue,
		PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM PerioFurcationDataC

	UNION ALL

	-- furcation D
	SELECT 
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		PerioValue,
		PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM PerioFurcationDataD

	UNION ALL

	-- suppuration
	SELECT
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		1 AS PerioValue,
		@suppurationMeasurementId AS PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM ExpandedMeasurements
	WHERE PerioSite IS NOT NULL AND SuppurationBleeding = 1 AND [MeasureCode] = 'PDEPTH'
	
	UNION ALL

	-- bleeding (on probing)
	SELECT
		PerioPatientChartId,
		PerioPatientChartToothId,
		ProviderId,
		PerioSite,
		1 AS PerioValue,
		@bleedingMeasurementId AS PerioChartMeasurementId,
		Salud1Id,
		Salud2Id
	FROM ExpandedMeasurements
	WHERE PerioSite IS NOT NULL AND SuppurationBleeding = 2 AND [MeasureCode] = 'PDEPTH'
		AND @useSixPointBleeding = 0	-- montreal has six point bleeding and treats gingivitus as bleeding
)
INSERT INTO dbo.PerioPatientChartData ([PerioPatientChartId], [PerioPatientChartToothId], [UserId], [ClinicId],
		[Site], [Value], [PerioChartMeasurementId], [MigrationSource1Id], [MigrationSource2Id])
	SELECT 
		PerioPatientChartId, 
		PerioPatientChartToothId, 
		ProviderId, 
		'UDH',
		PerioSite, 
		PerioValue, 
		PerioChartMeasurementId, 
		Salud1Id, 
		Salud2Id
	FROM AllMeasurementRecords
	WHERE PerioChartMeasurementId IS NOT NULL

INSERT INTO dbo.PerioPatientChart ([Id], [EpisodeId], [PatientId], [ProviderId], [ClinicId], [PerioChartId],
		[DateCreated], [DateCreated_TimeZone], [Status], [AuthStatus], [MigrationSourceId])
	SELECT 
		PerioPatientChartId, 
		EpisodeId, 
		PatientId, 
		ProviderId, 
		'UDH', 
		@perioChartId, 
		CreatedDateTimeOffset,
		@timezone, 
		1,
		CASE WHEN AuthorisedBy IS NULL THEN 0 ELSE 2 END,
		ChartRef
	FROM #ChartSummaries

INSERT INTO dbo.PerioPatientChartTooth ([Id], [PerioPatientChartId], [ToothNumber], [Supernumerary], [Missing], [MigrationSourceId])
	SELECT PerioPatientChartToothId, PerioPatientChartId, ToothNumber, 0, 0, 0
	FROM #AllTeeth

-- create attachment loss by summing pocket depth and recession on the same chart/tooth/site
DECLARE @assumePocketDepthIsZero AS VARCHAR(1024) = (SELECT [AssumePocketDepthIsZero] FROM dbo.MigrationConfigurationItemsTempStore)
DECLARE @assumeRecessionIsZero AS VARCHAR(1024) = (SELECT [AssumeRecessionIsZero] FROM dbo.MigrationConfigurationItemsTempStore)
DECLARE @attachmentMeasurementId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.PerioChartMeasurement WHERE [Deleted] = 0 AND [MeasurementType] = 0 AND [PerioChartId] = @perioChartId)
INSERT INTO dbo.PerioPatientChartData ([PerioPatientChartId], [PerioPatientChartToothId], [UserId], [ClinicId],
		[Site], [Value], [PerioChartMeasurementId], [MigrationSource3Id], [MigrationSource4Id])
	SELECT ppc.[Id], ppct.[Id], MIN(ppcd.[UserId]), MIN(ppcd.[ClinicId]), ppcd.[Site],
		SUM(CASE
			WHEN @assumePocketDepthIsZero = 'true' AND pcm.[MeasurementType] = 4 /* pocket depth */ AND ppcd.[Value] IS NULL THEN 0
			WHEN @assumeRecessionIsZero = 'true' AND pcm.[MeasurementType] = 6 /* recession */ AND ppcd.[Value] IS NULL THEN 0
			ELSE ppcd.[Value]
		END),
		@attachmentMeasurementId, MIN(ppcd.[Id]),
		CASE WHEN MIN(ppcd.[Id]) = MAX(ppcd.[Id]) THEN NULL ELSE MAX(ppcd.[Id]) END
	FROM dbo.PerioPatientChartData AS ppcd
	INNER JOIN dbo.PerioChartMeasurement AS pcm ON pcm.[Id] = ppcd.[PerioChartMeasurementId]
	INNER JOIN dbo.PerioPatientChartTooth AS ppct ON ppct.[Id] = ppcd.[PerioPatientChartToothId]
	INNER JOIN dbo.PerioPatientChart AS ppc  ON ppc.[Id] = ppcd.[PerioPatientChartId]
	WHERE pcm.[MeasurementType] IN (4 /* pocket depth */, 6 /* recession */)
		AND ppct.[Supernumerary] = 0
	GROUP BY ppc.[Id], ppct.[Id], ppct.[ToothNumber], ppcd.[Site]
	HAVING
		-- both values present, neither assumed zero
		(@assumePocketDepthIsZero = 'false' AND @assumeRecessionIsZero = 'false' AND COUNT(DISTINCT pcm.[MeasurementType]) = 2)
		-- pocket depth assumed zero, but a recession record exists
		OR (@assumePocketDepthIsZero = 'true' AND @assumeRecessionIsZero = 'false' AND COUNT(CASE WHEN pcm.[MeasurementType] = 6 /* recession */ THEN 1 END) > 0)
		-- recession assumed zero, but a pocket depth record exists
		OR (@assumeRecessionIsZero = 'true' AND @assumePocketDepthIsZero = 'false' AND COUNT(CASE WHEN pcm.[MeasurementType] = 4 /* pocket depth */ THEN 1 END) > 0)
	ORDER BY ppc.[Id], ppct.[ToothNumber] ASC, ppcd.[Site] ASC


DROP TABLE #ValidChartRefs
DROP TABLE #ChartSummaries
DROP TABLE #AllTeeth
DROP TABLE #ToothConversions

DROP FUNCTION dbo.fnSaludMigration_GetToothNumberFromUniversal
GO

DROP FUNCTION dbo.fnSaludMigration_GetSite
GO

/*
-- representative data from this migration - run this before and after making any optimisations, outputting
-- 'results to file', then compare the before and after files to verify that the optimisation hasn't
-- introduced any changes to the data

SELECT ppc.[PatientId], ppc.[ProviderId], ppc.[DateCreated], ppc.[AuthStatus], ep.[EpisodeNumber], ppc.[MigrationSourceId]
	FROM dbo.PerioPatientChart AS ppc
	INNER JOIN dbo.Episode AS ep ON ep.[Id] = ppc.[EpisodeId]
	ORDER BY ppc.[MigrationSourceId]

SELECT ppct.[ToothNumber], ppc.[MigrationSourceId]
	FROM dbo.PerioPatientChartTooth AS ppct
	INNER JOIN dbo.PerioPatientChart AS ppc ON ppc.[Id] = ppct.[PerioPatientChartId]
	ORDER BY ppc.[MigrationSourceId], ppct.[ToothNumber]

SELECT ppct.[ToothNumber], ppcd.[UserId], pcm.[Label], ppcd.[Site], ppcd.[Value], ppcd.[MigrationSource1Id], ppcd.[MigrationSource2Id]
	FROM dbo.PerioPatientChartData AS ppcd
	INNER JOIN dbo.PerioPatientChartTooth AS ppct ON ppct.[Id] = ppcd.[PerioPatientChartToothId]
	INNER JOIN dbo.PerioChartMeasurement AS pcm ON pcm.[Id] = ppcd.[PerioChartMeasurementId]
	ORDER BY ppcd.[MigrationSource1Id], ppcd.[MigrationSource2Id], ppct.[ToothNumber], ppcd.[Site], ppcd.[Value], pcm.[Label]
*/
