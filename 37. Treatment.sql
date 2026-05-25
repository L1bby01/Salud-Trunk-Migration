-- Treatment


IF COL_LENGTH('dbo.ChartPatientItem', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItem ADD [MigrationSource2Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ChartPatientItem', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItem ADD [MigrationSource3Id] VARCHAR(10) NULL END
IF COL_LENGTH('dbo.ChartPatientItemSurface', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemSurface ADD [MigrationSourceId] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ChartPatientItemTooth', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemTooth ADD [MigrationSource1Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ChartPatientItemTooth', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemTooth ADD [MigrationSource2Id] INT DEFAULT NULL END
GO

-- delete only the chart patient item rows (and associated tooth/surface rows) created by this migration
DELETE tChartPatientItemTooth
	FROM dbo.ChartPatientItemTooth AS tChartPatientItemTooth
	INNER JOIN dbo.ChartPatientItem AS tChartPatientItem ON tChartPatientItemTooth.[ChartPatientItemId] = tChartPatientItem.[Id]
	WHERE tChartPatientItem.[MigrationSource2Id] IS NOT NULL AND tChartPatientItem.[MigrationSource3Id] IS NOT NULL
GO

DELETE tChartPatientItemSurface
	FROM dbo.ChartPatientItemSurface AS tChartPatientItemSurface
	INNER JOIN dbo.ChartPatientItem AS tChartPatientItem ON tChartPatientItemSurface.[Id] = tChartPatientItem.[ToothSurfaceId]
	WHERE tChartPatientItem.[MigrationSource2Id] IS NOT NULL AND [MigrationSource3Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.ChartPatientItemConsent', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemConsent ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.ChartPatientItemConsent WHERE MigrationSourceId IS NOT NULL
GO

DELETE FROM dbo.ChartPatientItem WHERE [MigrationSource2Id] IS NOT NULL AND [MigrationSource3Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.ClinicalAuthorisation', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.ClinicalAuthorisation ADD [MigrationSource1Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ClinicalAuthorisation', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.ClinicalAuthorisation ADD [MigrationSource2Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.ClinicalAuthorisation WHERE [MigrationSource1Id] IS NOT NULL AND [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource3Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource4Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource4Id] INT DEFAULT NULL END
GO

DELETE tPatientClinicalNoteText
	FROM dbo.PatientClinicalNoteText AS tPatientClinicalNoteText
	INNER JOIN dbo.PatientClinicalNote AS tPatientClinicalNote ON tPatientClinicalNote.[PatientClinicalNoteTextId] = tPatientClinicalNoteText.[Id]
	WHERE tPatientClinicalNote.[MigrationSource3Id] IS NOT NULL AND tPatientClinicalNote.[MigrationSource4Id] IS NOT NULL
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource3Id] IS NOT NULL AND [MigrationSource4Id] IS NOT NULL 
GO

DROP INDEX IF EXISTS SaludMigration_TPlan_IDX1 ON DHS_EM_TREATMENT_PLANS
GO
CREATE NONCLUSTERED INDEX SaludMigration_TPlan_IDX1 ON DHS_EM_TREATMENT_PLANS (DATE_REMOVED)
INCLUDE(REFERENCE_NO, TXCOURSE_REF)
GO

DROP INDEX IF EXISTS SaludMigration_TStage_IDX1 ON DHS_EM_TREATMENT_STAGES
GO
CREATE NONCLUSTERED INDEX SaludMigration_TStage_IDX1 ON DHS_EM_TREATMENT_STAGES (DATE_REMOVED, TREATMENT_REF)
INCLUDE(STAGE_CODE, DATE_INSERTED, DATE_FINISHED, EM_TREATMENT_STAGES_ID, DISPLAY_ORDER)
GO


DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

-- The temporary table below is used to identify items that need to be linked via ChartItemLinkId
CREATE TABLE #TreatmentItems 
(
	CHART_REF VARCHAR(10) COLLATE database_default,
	ChartItemLinkId UNIQUEIDENTIFIER
)
INSERT INTO #TreatmentItems (CHART_REF, ChartItemLinkId)
	SELECT REFERENCE_NO, NEWID() 
	FROM DHS_EM_TREATMENT_PLANS tp
	JOIN DHS_EM_TREATMENT_STAGES ts ON ts.TREATMENT_REF = tp.REFERENCE_NO AND ts.DATE_REMOVED is null
	WHERE tp.DATE_REMOVED is null
	GROUP BY tp.REFERENCE_NO
	HAVING COUNT(1) > 1

CREATE NONCLUSTERED INDEX SaludMigration_#TreatmentItems_IDX1 ON #TreatmentItems (CHART_REF)
INCLUDE(ChartItemLinkId)

DECLARE @ToothNotation nvarchar(100)
DECLARE @BuccalFacialRule nvarchar(100)
DECLARE @PalatalLingualRule nvarchar(100)

select @ToothNotation = ToothNotation, @BuccalFacialRule = BuccalFacialRule, @PalatalLingualRule = PalatalLingualRule
from MigrationConfigurationItemsTempStore ts

-- create a temporary table to hold all treatment data
CREATE TABLE #TreatmentData (
	treatmentRef VARCHAR(10),
	dateTimeRemoved DATETIME,
	dateFinished DATE,
	dateTimeOffsetFinished DATETIMEOFFSET,
	PlanFinished DATETIME,
	dateInserted DATE,
	dateTimeOffsetInserted DATETIMEOFFSET,
	episodeId UNIQUEIDENTIFIER,
	chartItemId UNIQUEIDENTIFIER,
	resultingChartToothState INT,
	resultingPerioToothState INT,
	chartDescription NVARCHAR(256),
	chartCode NVARCHAR(20),
	graphicType INT,
	graphicColour NVARCHAR(32),
	pattern INT,
	graphicId UNIQUEIDENTIFIER,
	characters NVARCHAR(256),
	graphicSize INT,
	graphicLocation INT,
	canMoveGraphic BIT,
	canRotateGraphic BIT,
	showBackgroundColour BIT,
	showBorder BIT,
	orientation INT,
	canPlanOnPresentErupted BIT,
	canPlanOnPresentUnerupted BIT,
	canPlanOnAbsent BIT,
	canCompleteOnPresentErupted BIT,
	canCompleteOnPresentUnerupted BIT,
	canCompleteOnAbsent BIT,
	providerId VARCHAR(31),
	patientId VARCHAR(25),
	mouthArea VARCHAR(6),
	surfaceArea VARCHAR(12),
	authorised INT,
	authorisedBy VARCHAR(10),
	authorisedDate DATETIME,
	isStudent INT,
	toothText NVARCHAR(256),
	SurfacesText NVARCHAR(256),
	clinicalNoteText VARCHAR(4000),
	salud1Id INT,
	salud2Id VARCHAR(10),
	chartPatientItemId UNIQUEIDENTIFIER,
	encounterPlannedId UNIQUEIDENTIFIER,
	clinicPlannedId VARCHAR(11),
	encounterCompletedId UNIQUEIDENTIFIER,
	clinicCompletedId VARCHAR(11),
	courseOfTreatmentVisitId UNIQUEIDENTIFIER,
	toothSurfaceId UNIQUEIDENTIFIER,
	clinicalNoteTextId UNIQUEIDENTIFIER,
	ChartItemLinkId UNIQUEIDENTIFIER,
	PrimaryChartItem BIT
)
-- populate the temporary table with all treatment data
INSERT INTO #TreatmentData (treatmentRef, dateTimeRemoved, dateFinished, dateTimeOffsetFinished, PlanFinished, dateInserted,
		dateTimeOffsetInserted, episodeId, chartItemId, resultingChartToothState, resultingPerioToothState,
		chartDescription, chartCode, graphicType, graphicColour, pattern, graphicId, characters,
		graphicSize, graphicLocation, canMoveGraphic, canRotateGraphic, showBackgroundColour, showBorder,
		orientation, canPlanOnPresentErupted, canPlanOnPresentUnerupted, canPlanOnAbsent,
		canCompleteOnPresentErupted, canCompleteOnPresentUnerupted, canCompleteOnAbsent, providerId,
		patientId, mouthArea, surfaceArea, authorised, authorisedBy, authorisedDate, isStudent, toothText, SurfacesText,
		clinicalNoteText, salud1Id, salud2Id, chartPatientItemId, encounterPlannedId, clinicPlannedId,
		encounterCompletedId, clinicCompletedId, courseOfTreatmentVisitId, toothSurfaceId, clinicalNoteTextId, ChartItemLinkId, PrimaryChartItem)
	SELECT
		sStage.[TREATMENT_REF],
		sStage.[DATE_REMOVED],
		CAST(sStage.[DATE_FINISHED] AS DATE),
		Tzdb.ConvertZone(sStage.[DATE_FINISHED], @timezone, @timezone, 1, 1),
		sPlan.DATE_FINISHED as PlanFinished,
		CAST(sStage.[DATE_INSERTED] AS DATE),
		Tzdb.ConvertZone(sStage.[DATE_INSERTED], @timezone, @timezone, 1, 1),
		tEpisode.[Id],
		tChartItem.[Id],
		tChartItem.[ResultingChartToothState],
		tChartItem.[ResultingPerioToothState],
		tChartItem.[Description],
		tChartItem.[Code],
		tChartItem.[GraphicType],
		tChartItem.[ChartColour],
		tChartItem.[Pattern],
		tChartItem.[GraphicId],
		tChartItem.[Characters],
		tChartItem.[GraphicSize],
		tChartItem.[DefaultGraphicLocation],
		tChartItem.[CanMoveGraphic],
		tChartItem.[CanRotateGraphic],
		tChartItem.[ShowBackgroundColour],
		tChartItem.[ShowBorder],
		tChartItem.[GraphicOrientation],
		tChartItem.[CanPlanOnPresentErupted],
		tChartItem.[CanPlanOnPresentUnerupted],
		tChartItem.[CanPlanOnAbsent],
		tChartItem.[CanCompleteOnPresentErupted],
		tChartItem.[CanCompleteOnPresentUnerupted],
		tChartItem.[CanCompleteOnAbsent],
		COALESCE(sStage.[OPERATOR1], sStage.[OPERATOR2], sPlan.[INSERTED_BY], 'MIGRATION'),
		tEpisode.[PatientId],
		CASE WHEN sStage.[DISPLAY_ORDER] = f.MinOrder THEN sPlan.[MOUTH_AREA] END,
		CASE WHEN sStage.[DISPLAY_ORDER] = f.MinOrder THEN sPlan.[SURFACE] END,
		sPlan.[AUTHORISED],
		COALESCE(sPlan.[AUTHORISED_BY], sPlan.[INSERTED_BY], 'MIGRATION'),
		Tzdb.ConvertZone(COALESCE(sPlan.[AUTHORISED_DATE], sPlan.[DATE_INSERTED]), @timezone, @timezone, 1, 1),
		tProvider.[bIsStudent],
		CASE WHEN sStage.[DISPLAY_ORDER] = f.MinOrder THEN dbo.fnSaludMigration_GetToothText(sPlan.[DENTURES_TEETH_CODES]) END,
		CASE WHEN LEN(sPlan.SURFACE) > 0 and sStage.[DISPLAY_ORDER] = f.MinOrder 
				THEN dbo.fnSaludMigration_GetMouthAreaSurface(sPlan.MOUTH_AREA, sPlan.SURFACE, @ToothNotation,
				@BuccalFacialRule, @PalatalLingualRule) END,
		CASE WHEN LEN(sPlan.[NOTES]) > 0 AND sStage.[DISPLAY_ORDER] = f.MinOrder
			 THEN CASE WHEN LEN(sStage.NOTES) > 0 THEN sPlan.[NOTES] + '; ' + COALESCE(sStage.[NOTES],'') 
				ELSE sPlan.[NOTES] END
		ELSE CASE WHEN LEN(sStage.[NOTES]) > 0 THEN sStage.[Notes] END END,
		sStage.[EM_TREATMENT_STAGES_ID],
		sPlan.[REFERENCE_NO],
		NEWID(),
		ePlanned.[Id],
		COALESCE(ePlanned.[ClinicId], 'UDH'),
		eCompleted.[Id],
		eCompleted.[ClinicId],
		COALESCE(CompletedVisitId, PlannedVisitId),
		CASE WHEN sStage.DISPLAY_ORDER = f.MinOrder and sPlan.SURFACE is not null THEN NEWID() end,
		NEWID(),
		ti.ChartItemLinkId,
		0 as PrimaryChartItem -- to be updated in ChartPatientFee migration
	FROM dbo.DHS_EM_TREATMENT_STAGES AS sStage
	INNER JOIN dbo.DHS_EM_TREATMENT_PLANS AS sPlan ON sPlan.[REFERENCE_NO] = sStage.[TREATMENT_REF] AND sPlan.[DATE_REMOVED] IS NULL
	LEFT JOIN #TreatmentItems ti on sPlan.REFERENCE_NO = ti.CHART_REF
	INNER JOIN (SELECT [CODE], MIN([DISPLAY_ORDER]) AS MinOrder FROM dbo.DHS_TREATMENT_STAGES GROUP BY [CODE]) f ON f.[CODE] = sPlan.[TX_CODE]
	INNER JOIN dbo.Episode AS tEpisode ON sStage.[EPISODE_NO] = LEFT(tEpisode.[EpisodeNumber], 10) COLLATE DATABASE_DEFAULT
	LEFT JOIN dbo.ChartItem AS tChartItem ON tChartItem.[Code] COLLATE DATABASE_DEFAULT = sStage.[STAGE_CODE]
	JOIN dbo.ChangedCOTNumbersWithTreatment ctm ON sPlan.[REFERENCE_NO] = ctm.[TreatmentRef] 
	INNER JOIN dbo.CourseOfTreatment AS tCourseOfTreatment ON LEFT(tCourseOfTreatment.[COTNUMBER], 10) COLLATE DATABASE_DEFAULT = COALESCE(ctm.[NEW_TXCOURSE_REF], sPlan.TXCOURSE_REF)
	OUTER APPLY (
		SELECT TOP 1 e1.[Id], e1.[ClinicId], cv.Id as PlannedVisitId
		FROM dbo.CourseOfTreatmentVisit AS cv
		INNER JOIN dbo.Encounter e1 ON cv.[EncounterId] = e1.[Id]
			AND CAST(e1.[EncounterDate] AS DATE) = CAST(sStage.[DATE_INSERTED] AS DATE) 
		WHERE cv.[CourseOfTreatmentId] = tCourseOfTreatment.[Id]
		ORDER BY e1.[Id]
	) ePlanned
	OUTER APPLY (
		SELECT TOP 1 e2.[Id], e2.[ClinicId], cv.Id as CompletedVisitId
		FROM dbo.CourseOfTreatmentVisit AS cv
		INNER JOIN dbo.Encounter AS e2 ON cv.[EncounterId] = e2.[Id]
			AND CAST(e2.[EncounterDate] AS DATE) = CAST(COALESCE(sStage.[DATE_FINISHED],sPlan.DATE_FINISHED) AS DATE) 
		WHERE cv.[CourseOfTreatmentId] = tCourseOfTreatment.[Id]
		ORDER BY e2.[Id]
	) eCompleted
	LEFT JOIN dbo.DENTIST4 AS tProvider ON tProvider.[code] COLLATE DATABASE_DEFAULT = COALESCE(sStage.[OPERATOR1], sStage.[OPERATOR2], sPlan.[INSERTED_BY])
	WHERE sStage.[DATE_REMOVED] IS NULL AND tChartItem.[Id] IS NOT NULL


-- create tooth records (but not supernumerary tooth records - this is done in a separate script)
INSERT INTO dbo.ChartPatientItemTooth ([ChartPatientItemId], [ToothNumber], [Supernumerary], [ChartToothState],
		[PerioToothState], [MigrationSource1Id], [MigrationSource2Id])
	SELECT 
		td.chartPatientItemId,
		CAST(td.mouthArea AS INT),
		0,
		COALESCE(td.resultingChartToothState, 0),
		COALESCE(td.resultingPerioToothState, 0),
		td.salud1Id,
		td.salud2Id
	FROM #TreatmentData td
	WHERE td.mouthArea IS NOT NULL AND td.mouthArea LIKE '[1-8][1-8]'

-- create surface records
INSERT INTO dbo.ChartPatientItemSurface ([Id], [BuccoCervical], [LinguoCervical], [DistoBuccalRoot], [MesialRoot],
		[MesioBuccalRoot], [DistalRoot], [Buccal], [Distal], [OcclusalIncisal], [PalatalLingual], [DistoLingual],
		[MesioLingual], [Mesial], [MigrationSourceId])
	SELECT 
		td.toothSurfaceId,
		CASE WHEN surfaceArea LIKE '%1%' THEN 1 ELSE 0 END,
		CASE WHEN surfaceArea LIKE '%2%' THEN 1 ELSE 0 END,
		CASE WHEN surfaceArea LIKE '%3%' THEN 1 ELSE 0 END,
		CASE WHEN surfaceArea LIKE '%4%' THEN 1 ELSE 0 END,
		CASE WHEN surfaceArea LIKE '%5%' THEN 1 ELSE 0 END,
		CASE WHEN surfaceArea LIKE '%6%' THEN 1 ELSE 0 END,
		CASE WHEN surfacesText LIKE '%B%' or surfacesText LIKE '%F%' or surfacesText LIKE '%V%'  THEN 1 ELSE 0 END,
		CASE WHEN surfacesText LIKE '%D%' THEN 1 ELSE 0 END,
		CASE WHEN surfacesText LIKE '%O%' or surfacesText LIKE '%I%' THEN 1 ELSE 0 END,
		CASE WHEN (surfacesText LIKE '%P%' or surfacesText LIKE '%L%') AND RIGHT(td.mouthArea, 1) < '6' THEN 1 ELSE 0 END,	-- non-molar
		CASE WHEN (surfacesText LIKE '%P%' or surfacesText LIKE '%L%')  AND RIGHT(td.mouthArea, 1) > '5' THEN 1 ELSE 0 END,	-- molar
		CASE WHEN (surfacesText LIKE '%P%' or surfacesText LIKE '%L%')  AND RIGHT(td.mouthArea, 1) > '5' THEN 1 ELSE 0 END,	-- molar
		CASE WHEN surfacesText LIKE '%M%' THEN 1 ELSE 0 END,
		td.salud2Id
	FROM #TreatmentData td
		WHERE td.surfaceArea IS NOT NULL

-- create chart patient item records
INSERT INTO dbo.ChartPatientItem ([Id], [Order], [Status], [DatePlanned], [DatePlannedEntered],
		[DateCompleted], [DateCompletedEntered], [ChartModel], [EpisodeId], [EncounterPlannedId],
		[EncounterCompletedId], [ChartItemId], [CourseOfTreatmentVisitId], [ProviderPlannedId],
		[ProviderCompletedId], [ClinicPlannedId], [ClinicCompletedId], [PatientId], [ToothSurfaceId],
		[ToothText], [SurfacesText], [ChartDescription], [ChartItemCode], [ChartType],
		[GraphicType], [GraphicColour], [Pattern], [AuthStatus], [CustomGraphicId],
		[Characters], [GraphicSize], [GraphicLocation], [CanMoveGraphic], [CanRotateGraphic],
		[ShowBackgroundColour], [ShowBorder], [Orientation], [X], [Y], [CanPlanOnPresentErupted],
		[CanPlanOnPresentUnerupted], [CanPlanOnAbsent], [CanCompleteOnPresentErupted],
		[CanCompleteOnPresentUnerupted], [CanCompleteOnAbsent], [Quantity], ChartItemLinkId, PrimaryChartItem,
		[MigrationSource2Id], [MigrationSource3Id])
	SELECT 
		td.chartPatientItemId,
		0, -- order - fixed later
		CASE
			WHEN td.dateTimeRemoved IS NOT NULL THEN 1000 -- ePatientItemStatus.Voided
			WHEN td.dateFinished IS NOT NULL THEN 3 -- ePatientItemStatus.Locked
			ELSE 1 -- ePatientItemStatus.Planned
		END,
		td.dateInserted,
		td.dateTimeOffsetInserted,
		td.dateFinished,
		td.dateTimeOffsetFinished,
		0, -- enumChartModel.Patient
		td.episodeId,
		td.encounterPlannedId,
		td.encounterCompletedId,
		td.chartItemId,
		td.courseOfTreatmentVisitId,
		td.providerId,
		CASE WHEN td.dateFinished IS NOT NULL THEN td.providerId ELSE NULL END,
		COALESCE(td.clinicPlannedId, 'UDH'),
		CASE WHEN td.dateFinished IS NOT NULL THEN COALESCE(td.clinicCompletedId, 'UDH') ELSE NULL END,
		td.patientId,
		td.toothSurfaceId,
--		0, -- eConsentStatus.NotRequired
		CASE 
			WHEN td.toothText IS NOT NULL AND LEN(td.toothText) > 0 THEN td.toothText
			WHEN td.mouthArea IS NOT NULL AND (td.mouthArea LIKE '[1-8][1-8]' OR td.mouthArea LIKE 'X[1-8][1-8]')
				THEN REPLACE(td.mouthArea, 'X', 'S')
			ELSE NULL 
		END, -- ToothText
		SurfacesText,
		td.chartDescription,
		td.chartCode,
		0, -- eChartItemType.Treatment
		td.graphicType,
		td.graphicColour,
		td.pattern,
		CASE
			WHEN td.authorised = -1 AND td.authorisedBy IS NOT NULL AND td.authorisedDate IS NOT NULL AND td.PlanFinished is Not null and td.encounterCompletedId IS NOT NULL
				THEN 2 -- eAuthorisationStatus.Complete - note condition is duplicated below when creating clinical authorisation records
			WHEN td.encounterCompletedId IS NULL AND (td.isStudent = 1 or td.providerId = 'MIGRATION') and td.PlanFinished is null
				THEN 1 -- eAuthorisationStatus.Pending - note condition is duplicated below when creating clinical authorisation records
			ELSE 0 -- eAuthorisationStatus.NotRequired
		END,
		CASE WHEN td.graphicType = 1 THEN td.graphicId ELSE NULL END, -- CustomGraphicId
		td.characters,
		td.graphicSize,
		td.graphicLocation,
		td.canMoveGraphic,
		td.canRotateGraphic,
		td.showBackgroundColour,
		td.showBorder,
		td.orientation,
		0, -- X
		0, -- Y
		td.canPlanOnPresentErupted,
		td.canPlanOnPresentUnerupted,
		td.canPlanOnAbsent,
		td.canCompleteOnPresentErupted,
		td.canCompleteOnPresentUnerupted,
		td.canCompleteOnAbsent,
		1, -- Quantity
		ChartItemLinkId,
		PrimaryChartItem,
		td.salud1Id,
		td.salud2Id
	FROM #TreatmentData td

INSERT INTO dbo.ChartPatientItemConsent (ChartPatientItemId, ConsentStatus, PatientId, CourseOfTreatmentId, MigrationSourceId)
SELECT	cpi.Id,
		0,  -- Consent not required
		cpi.PatientId,
		cv.CourseOfTreatmentId,
		cpi.MigrationSource2Id
FROM	ChartPatientItem cpi
JOIN	CourseOfTreatmentVisit cv on cpi.CourseOfTreatmentVisitId = cv.id
JOIN	CourseOfTreatment ct on ct.Id = cv.CourseOfTreatmentId
WHERE	cpi.ChartType = 0 and cpi.Deleted = 0

INSERT INTO dbo.ClinicalAuthorisation ([EpisodeId], [EncounterId], [Authorisee], [AuthorisationCreated],
		[AuthorisationGiven], [EntityType], [EntityId], [MigrationSource1Id], [MigrationSource2Id])
	SELECT
		td.episodeId,
		td.encounterCompletedId,
		td.authorisedBy,
		td.authorisedDate,
		td.authorisedDate,
		6, -- eClinicalAuthorisationEntityTypes.Treatment
		td.chartPatientItemId,
		td.salud1Id,
		td.salud2Id
	FROM #TreatmentData td
	WHERE td.authorised = -1 AND td.authorisedBy IS NOT NULL AND td.authorisedDate IS NOT NULL and td.PlanFinished is not null
		AND td.encounterCompletedId IS NOT NULL	-- completed authorised treatment - note condition is duplicated above setting chart patient item auth status

INSERT INTO dbo.ClinicalAuthorisation ([EpisodeId], [EncounterId], [Authorisee], [AuthorisationCreated],
		[EntityType], [EntityId], [MigrationSource1Id], [MigrationSource2Id])
	SELECT
		td.episodeId,
		td.encounterPlannedId,
		td.ProviderId,
		td.authorisedDate,
		6, -- eClinicalAuthorisationEntityTypes.Treatment
		td.chartPatientItemId,
		td.salud1Id,
		td.salud2Id
	FROM #TreatmentData AS td
	WHERE /*td.authorised = -1 AND td.authorisedBy IS NOT NULL AND td.authorisedDate IS NOT NULL*/ td.PlanFinished is null
		 and td.encounterCompletedId IS NULL AND (td.isStudent = 1 or td.providerId = 'MIGRATION')	-- authorised planned treatment by students - note condition is duplicated above setting chart patient item auth status

INSERT INTO dbo.PatientClinicalNoteText ([Id], [ClinicalNoteText])
	SELECT
		td.ClinicalNoteTextId,
		td.ClinicalNoteText
	FROM #TreatmentData AS td
		WHERE td.ClinicalNoteText IS NOT NULL

INSERT INTO dbo.PatientClinicalNote ([PatientId], [EpisodeId], [EncounterId], [Status], [PatientClinicalNoteTextId],
		[DateEntered], [ProviderId], [ClinicId], [Attached], [ContextualReferenceId], [ContextualDetail],
		[AuthStatus], [MigrationSource3Id], [MigrationSource4Id])
	SELECT
		td.patientId,
		td.episodeId,
		COALESCE(td.encounterCompletedId, td.encounterPlannedId),
		1, -- ePatientClinicalNoteStatus.Confirmed
		td.clinicalNoteTextId,
		td.dateTimeOffsetInserted,
		td.providerId,
		COALESCE(td.clinicCompletedId, td.clinicPlannedId),
		4, -- eAttached.Contextual
		td.chartPatientItemId,
		2, -- eContextualDetail.ClinicalCharting,
		0, -- eAuthorisationStatus.NotRequired
		td.salud1Id,
		td.salud2Id
	FROM #TreatmentData AS td
		WHERE td.ClinicalNoteText IS NOT NULL

DROP TABLE #TreatmentItems
DROP TABLE #TreatmentData
GO


