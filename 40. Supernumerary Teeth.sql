-- Supernumerary Teeth


IF COL_LENGTH('dbo.ChartPatientItem', 'MigrationSource4Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItem ADD [MigrationSource4Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ChartPatientItemTooth', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemTooth ADD [MigrationSource3Id] INT DEFAULT NULL END
GO

DELETE FROM dbo.ChartPatientItem WHERE [MigrationSource4Id] IS NOT NULL
GO

DELETE FROM dbo.ChartPatientItemTooth WHERE [MigrationSource3Id] IS NOT NULL
GO

----------------------------------------------------------------------------------------------------------

IF OBJECT_ID (N'dbo.fnSaludMigration_SupernumeraryXoffset', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_SupernumeraryXoffset
GO
CREATE FUNCTION dbo.fnSaludMigration_SupernumeraryXoffset (
	@toothNumber INTEGER)
RETURNS NUMERIC(18,4)
AS
/*************************************************************************************************
Description: Returns Supernumerary X offset Value - taken from clinical migration script
*************************************************************************************************/
BEGIN
	DECLARE @xOffset NUMERIC(18,4) = 
    (CASE 
        WHEN @toothNumber = 11 THEN -24.5900
        WHEN @toothNumber = 12 THEN -24.5800
        WHEN @toothNumber = 13 THEN -22.1800
        WHEN @toothNumber = 14 THEN -19.1100
        WHEN @toothNumber = 15 THEN -19.1100
        WHEN @toothNumber = 16 THEN -29.5900
        WHEN @toothNumber = 17 THEN -26.6300
        WHEN @toothNumber = 18 THEN -23.6700
        WHEN @toothNumber = 21 THEN 24.5900
        WHEN @toothNumber = 22 THEN 24.5800
        WHEN @toothNumber = 23 THEN 22.1800
        WHEN @toothNumber = 24 THEN 19.1100
        WHEN @toothNumber = 25 THEN 19.1100
        WHEN @toothNumber = 26 THEN 29.5900
        WHEN @toothNumber = 27 THEN 26.6300
        WHEN @toothNumber = 28 THEN 23.6700
        WHEN @toothNumber = 31 THEN 20.2500
        WHEN @toothNumber = 32 THEN 20.2500
        WHEN @toothNumber = 33 THEN 22.1800
        WHEN @toothNumber = 34 THEN 22.2800
        WHEN @toothNumber = 35 THEN 22.2800
        WHEN @toothNumber = 36 THEN 29.5900
        WHEN @toothNumber = 37 THEN 26.6300
        WHEN @toothNumber = 38 THEN 23.9600
        WHEN @toothNumber = 41 THEN -20.2500
        WHEN @toothNumber = 42 THEN -20.2500
        WHEN @toothNumber = 43 THEN -22.1800
        WHEN @toothNumber = 44 THEN -22.2800
        WHEN @toothNumber = 45 THEN -22.2800
        WHEN @toothNumber = 46 THEN -29.5900
        WHEN @toothNumber = 47 THEN -26.6300
        WHEN @toothNumber = 48 THEN -23.9600
        WHEN @toothNumber = 51 THEN -19.6700
        WHEN @toothNumber = 52 THEN -19.6700
        WHEN @toothNumber = 53 THEN -17.7400
        WHEN @toothNumber = 54 THEN -18.3400
        WHEN @toothNumber = 55 THEN -20.1200
        WHEN @toothNumber = 61 THEN 19.6700
        WHEN @toothNumber = 62 THEN 19.6700
        WHEN @toothNumber = 63 THEN 17.7400
        WHEN @toothNumber = 64 THEN 18.3400
        WHEN @toothNumber = 65 THEN 20.1200
        WHEN @toothNumber = 71 THEN 16.2000
        WHEN @toothNumber = 72 THEN 16.2000
        WHEN @toothNumber = 73 THEN 17.7400
        WHEN @toothNumber = 74 THEN 18.3400
        WHEN @toothNumber = 75 THEN 20.1200
        WHEN @toothNumber = 81 THEN -16.1900
        WHEN @toothNumber = 82 THEN -16.2000
        WHEN @toothNumber = 83 THEN -17.7400
        WHEN @toothNumber = 84 THEN -18.3400
        WHEN @toothNumber = 85 THEN -20.1200
        ELSE 0
	END)

	RETURN @xOffset
END
GO

----------------------------------------------------------------------------------------------------------

IF OBJECT_ID (N'dbo.fnSaludMigration_SupernumeraryYoffset', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_SupernumeraryYoffset
GO
CREATE FUNCTION dbo.fnSaludMigration_SupernumeraryYoffset (
	@toothNumber INTEGER)
RETURNS NUMERIC(18,4)
AS
/*************************************************************************************************
Description: Returns Supernumerary Y offset Value - taken from clinical migration script
*************************************************************************************************/
BEGIN
	DECLARE @yOffset NUMERIC(18,4) = 
    (CASE 
		WHEN @toothNumber BETWEEN 11 AND 18 THEN -20.00 
		WHEN @toothNumber BETWEEN 21 AND 28 THEN -20.00 
		WHEN @toothNumber BETWEEN 31 AND 38 THEN  20.00 
		WHEN @toothNumber BETWEEN 41 AND 48 THEN  20.00 
		WHEN @toothNumber BETWEEN 51 AND 55 THEN -20.00 
		WHEN @toothNumber BETWEEN 51 AND 55 THEN -20.00 
		WHEN @toothNumber BETWEEN 61 AND 65 THEN -20.00 
		WHEN @toothNumber BETWEEN 71 AND 75 THEN  20.00 
		WHEN @toothNumber BETWEEN 81 AND 85 THEN  20.00 
		ELSE 0
	END)

	RETURN @yOffset
END
GO

----------------------------------------------------------------------------------------------------------

DROP TABLE IF EXISTS #SupernumeraryTeeth
GO

CREATE TABLE #SupernumeraryTeeth (
	Id UNIQUEIDENTIFIER NOT NULL DEFAULT NEWID(),
	chartPatientItemId UNIQUEIDENTIFIER,
	patientId VARCHAR(25),
	toothText NVARCHAR(256),
	rawToothNumber INT,
	chartItemId UNIQUEIDENTIFIER,
	chartItemCode NVARCHAR(20),
	migrationSource1Id INT,
	migrationSource2Id INT,
	migrationSource3Id INT,
	CONSTRAINT UQ_Supernumerary_Patient_Tooth UNIQUE (patientId, rawToothNumber)
)

-- get the details of the supernumerary chart item, creating it if it does not exist
IF NOT EXISTS (SELECT 1 FROM dbo.ChartItem WHERE [GraphicType] = 10 AND [Deleted] = 0)
	INSERT INTO dbo.ChartItem ([Code], [Description], [Type], [GraphicType], [Characters], [GraphicSize], [DefaultGraphicLocation],
			[CanRotateGraphic], [CanMoveGraphic], [Chartcolour], [CanPlanOnPresentErupted], [CanPlanOnPresentUnerupted],
			[CanPlanOnAbsent], [CanCompleteOnPresentErupted], [CanCompleteOnPresentUnerupted], [CanCompleteOnAbsent],
			[DefaultQuantity], [PromptRule], [DMFCount], [ExcludeFromReports], [AllowOnAnterior], [AllowOnPremolar], [AllowOnMolar])
		VALUES ('SUPRNUM', 'Supernumerary Tooth', 1 /* eChartItemType.Treatment */, 10 /* eChartItemGraphic.Supernumerary */,
			N'©©', 24, 0 /* eChartItemGraphicLocation.ClickPoint */, 1, 1, '#00FF00', 1, 1, 1, 1, 1, 1, 1, 0, 5, 1, 1, 1, 1)
DECLARE @supernumeraryId AS UNIQUEIDENTIFIER, @supernumeraryCode AS NVARCHAR(20), @supernumeraryDescription AS NVARCHAR(256),
	@supernumeraryGraphicColour AS NVARCHAR(32), @supernumeraryGraphicType AS INT, @supernumeraryCharacters AS NVARCHAR(256),
	@supernumeraryGraphicSize AS INT, @supernumeraryGraphicLocation AS INT
SELECT TOP 1 @supernumeraryId = [Id], @supernumeraryCode = [Code], @supernumeraryDescription = [Description],
		@supernumeraryGraphicColour = [ChartColour], @supernumeraryGraphicType = [GraphicType], @supernumeraryCharacters = [Characters],
		@supernumeraryGraphicSize = [GraphicSize], @supernumeraryGraphicLocation = [DefaultGraphicLocation]
	FROM dbo.ChartItem
	WHERE [GraphicType] = 10 AND [Deleted] = 0

-- add all the treatment that has a supernumerary code, and all other treatment on a supernumerary tooth,
-- but each patient/tooth number combination can appear only once, prioritising the supernumerary code item
-- if there is more than one patient/tooth number combination
;WITH Src AS (
    SELECT
        cpi.Id AS chartPatientItemId,
        cpi.PatientId,
        CASE WHEN cpi.ToothText LIKE 'S%' THEN cpi.ToothText ELSE 'S' + CAST(cpi.ToothText AS VARCHAR(10)) END AS toothText,
        TRY_CAST(REPLACE(cpi.ToothText, 'S', '') AS INT) AS RawToothNumber,
        ci.Id AS chartItemId,
        ci.Code AS chartItemCode,
        cpi.MigrationSource1Id,
        cpi.MigrationSource2Id,
        cpi.MigrationSource3Id,
        ROW_NUMBER() OVER (
            PARTITION BY cpi.PatientId, TRY_CAST(REPLACE(cpi.ToothText, 'S', '') AS INT)
            ORDER BY CASE WHEN ci.Code = 'K00.1' THEN 0 ELSE 1 END, cpi.Id
        ) AS rn -- pick a single row for a combination of the same patientId and RawToothNumber
    FROM dbo.ChartPatientItem AS cpi
    LEFT JOIN dbo.ChartItem AS ci ON ci.Id = cpi.ChartItemId
    WHERE ((cpi.ChartItemCode = @supernumeraryCode AND cpi.ToothText IS NOT NULL AND cpi.ToothText <> '') OR cpi.ToothText LIKE 'S%')
)
INSERT INTO #SupernumeraryTeeth ([chartPatientItemId], [patientId], [toothText], [rawToothNumber],
		[chartItemId], [chartItemCode], [migrationSource1Id], [migrationSource2Id], [migrationSource3Id])
	SELECT s.chartPatientItemId, s.PatientId, s.toothText, s.RawToothNumber, s.chartItemId, s.chartItemCode,
		s.MigrationSource1Id, s.MigrationSource2Id, s.MigrationSource3Id
	FROM Src s
	WHERE s.rn = 1
	  AND s.RawToothNumber IS NOT NULL
	  AND NOT EXISTS (SELECT 1 FROM #SupernumeraryTeeth t
			WHERE t.patientId COLLATE DATABASE_DEFAULT = s.PatientId
			  AND t.rawToothNumber = s.RawToothNumber)

-- add a supernumerary treatment for all patient/tooth number combinations where there isn't already
-- a supernumerary treatment for that patient/tooth number
INSERT INTO dbo.ChartPatientItem ([Id], [Order], [Status], [DefaultDentition], [ChartModel], [DatePlanned],
		[DatePlannedEntered], [DateCompleted], [DateCompletedEntered], [ChartItemId], [PatientId], [ToothText],
		[ChartDescription], [ChartItemCode], [ChartType], [GraphicType], [GraphicColour], [Characters], [GraphicSize],
		[GraphicLocation], [X], [Y], [CanMoveGraphic], [CanRotateGraphic], [CanPlanOnPresentErupted],
		[CanPlanOnPresentUnerupted], [CanPlanOnAbsent], [CanCompleteOnPresentErupted], [CanCompleteOnPresentUnerupted],
		[CanCompleteOnAbsent], [Quantity], [MigrationSource1Id], [MigrationSource2Id], [MigrationSource3Id],
		[MigrationSource4Id])
	SELECT supernumeraryTeeth.[Id], 0, 2 /* ePatientItemStatus.Completed */, 0, 0 /* enumChartModel.Patient */, 
		earliestCompleted.[earliestDateCompletedMinusOneDay], earliestCompleted.[earliestDateCompletedEnteredMinusOneDay],
		earliestCompleted.[earliestDateCompletedMinusOneDay], earliestCompleted.[earliestDateCompletedEnteredMinusOneDay],
		@supernumeraryId, supernumeraryTeeth.[patientId], supernumeraryTeeth.[toothText],
		@supernumeraryDescription, @supernumeraryCode, 1 /* eChartItemType.ExistingCondition */,
		@supernumeraryGraphicType, @supernumeraryGraphicColour, @supernumeraryCharacters,
		@supernumeraryGraphicSize, @supernumeraryGraphicLocation,
		dbo.fnSaludMigration_SupernumeraryXoffset(supernumeraryTeeth.[rawToothNumber]),
		dbo.fnSaludMigration_SupernumeraryYoffset(supernumeraryTeeth.[rawToothNumber]),
		1, 1, 1, 1, 1, 1, 1, 1, 1,
		supernumeraryTeeth.[migrationSource1Id], supernumeraryTeeth.[migrationSource2Id], supernumeraryTeeth.[migrationSource3Id], 1
	FROM #SupernumeraryTeeth AS supernumeraryTeeth
	OUTER APPLY (
		SELECT TOP 1 DATEADD(DAY, -1, [DateCompleted]) AS earliestDateCompletedMinusOneDay,
			DATEADD(DAY, -1, [DateCompletedEntered]) AS earliestDateCompletedEnteredMinusOneDay
		FROM dbo.ChartPatientItem AS tChartPatientItem
		WHERE tChartPatientItem.[PatientId] COLLATE DATABASE_DEFAULT = supernumeraryTeeth.[patientId]
			AND tChartPatientItem.[DateCompleted] IS NOT NULL
			AND tChartPatientItem.[ChartType] IN (0 /* eChartItemType.Treatment */, 1 /* eChartItemType.ExistingCondition */)
		ORDER BY tChartPatientItem.[DateCompleted] ASC, tChartPatientItem.[Id] ASC
	) AS earliestCompleted
	WHERE supernumeraryTeeth.[chartItemCode] <> @supernumeraryCode

-- add a supernumerary tooth for all supernumerary treatments
INSERT INTO dbo.ChartPatientItemTooth ([ToothNumber], [Supernumerary], [ChartToothState], [PerioToothState], [ChartPatientItemId],
		[MigrationSource1Id], [MigrationSource2Id], [MigrationSource3Id])
	SELECT supernumeraryTeeth.[rawToothNumber], 1, COALESCE(tChartItem.[ResultingChartToothState], 0),
		COALESCE(tChartItem.[ResultingPerioToothState], 0),
		CASE WHEN supernumeraryTeeth.[chartItemCode] = @supernumeraryCode THEN supernumeraryTeeth.[chartPatientItemId] ELSE supernumeraryTeeth.[Id] END,
		supernumeraryTeeth.[MigrationSource1Id], supernumeraryTeeth.[MigrationSource2Id], 1
	FROM #SupernumeraryTeeth AS supernumeraryTeeth
	LEFT JOIN dbo.ChartItem AS tChartItem ON tChartItem.[Id] = supernumeraryTeeth.[chartItemId]

-- fix the tooth text and x/y positions for all the supernumerary charting from the dentition migration
UPDATE tChartPatientItem
	SET
		tChartPatientItem.[ToothText] = CASE WHEN [ToothText] LIKE '[1-8][1-8]' THEN 'S' + [ToothText] ELSE [ToothText] END,
		tChartPatientItem.[X] = dbo.fnSaludMigration_SupernumeraryXoffset(tChartPatientItemTooth.[ToothNumber]),
		tChartPatientItem.[Y] = dbo.fnSaludMigration_SupernumeraryYoffset(tChartPatientItemTooth.[ToothNumber])
	FROM dbo.ChartPatientItem AS tChartPatientItem
	INNER JOIN dbo.ChartPatientItemTooth AS tChartPatientItemTooth ON tChartPatientItemTooth.[ChartPatientItemId] = tChartPatientItem.[Id]
	WHERE [MigrationSource4Id] IS NULL AND [GraphicType] = 10 /* eChartItemGraphic.Supernumerary */


DROP TABLE IF EXISTS #SupernumeraryTeeth
GO

IF OBJECT_ID (N'dbo.fnSaludMigration_SupernumeraryXoffset', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_SupernumeraryXoffset
IF OBJECT_ID (N'dbo.fnSaludMigration_SupernumeraryYoffset', N'FN') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_SupernumeraryYoffset
GO
