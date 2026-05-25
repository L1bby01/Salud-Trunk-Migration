-- Treatment Planning and Diagnosis Codes

/*

        CourseOfTreatmentType          CourseOfTreatment              CourseOfTreatmentVisit   
               [Id]             [CourseOfTreatmentTypeId] [Id]     [CourseOfTreatmentId] [Id] 
                ^                           ^              ^                 ^            ^
                |                           |              |                 |            |   
                -----------------------------              -------------------            |
                                                                                          |
                                                                                          |
          ---------------------------------------------------------------                 |
          |                                                             |                 |
          |                           ------------------------          |                 |                  --------------------
          |                           |                      |          |                 |                  |                  |
          v                           v                      v          v                 v                  v                  v
   [ChartPatientItemId]              [Id]             [ToothSurfaceId] [Id] [CourseOfTreatmentVisitId] [ChartItemId]           [Id]
  ChartPatientItemTooth     ChartPatientItemSurface                        ChartPatientItem                                 ChartItem
                                                                                                                                ^
                                                                                                                                |
                                                          ----------------------------          -----------------               |
                                                          |                          |          |               |               |
                                                          v                          v          v               V               v
                                                         [Id]                [DiagnosisTypeId] [Id]     [DiagnosisCodeId] [ChartItemId]
                                                   DiagnosisCodeType               DiagnosisCode             ChartItemDiagnosisCode

*/

IF COL_LENGTH('dbo.DiagnosisCodeType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DiagnosisCodeType ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.DiagnosisCodeType WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.DiagnosisCode', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DiagnosisCode ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.DiagnosisCode WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ChartItemDiagnosisCode', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ChartItemDiagnosisCode ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.ChartItemDiagnosisCode WHERE [MigrationSourceId] IS NOT NULL
GO

-- note must only delete records from this migration, and not from the dentition migration
IF COL_LENGTH('dbo.ChartPatientItem', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItem ADD [MigrationSource2Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ChartPatientItemSurface', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemSurface ADD [MigrationSourceId] INT DEFAULT NULL END
IF COL_LENGTH('dbo.ChartPatientItemTooth', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemTooth ADD [MigrationSource1Id] INT DEFAULT NULL END
GO

DELETE cpt
from ChartPatientItemTooth cpt
join ChartPatientItem cpi on cpt.ChartPatientItemId = cpi.Id and cpi.ChartType in (1,2)  and cpi.GraphicType <> 10
GO

DELETE cps
FROM ChartPatientItemSurface cps
join ChartPatientItem cpi on cpi.ChartType in (1,2) and cpi.toothSurfaceId = cps.Id and cpi.GraphicType <> 10

GO

DELETE FROM dbo.ChartPatientItem WHERE ChartType in (1,2) and [MigrationSource2Id] IS NOT NULL and GraphicType <> 10
GO

IF COL_LENGTH('dbo.Encounter', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.Encounter ADD [MigrationSource2Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.Encounter WHERE [MigrationSource2Id] IS NOT NULL
GO

DROP INDEX IF EXISTS SaludMigration_EpisodeDiagnosis_IX1 ON DHS_EPISODE_DIAGNOSIS
GO

CREATE NONCLUSTERED INDEX SaludMigration_EpisodeDiagnosis_IX1 ON DHS_EPISODE_DIAGNOSIS
(
	DATE_REMOVED,
	AUTHORISED_INSERTED,
	EPISODE_REF
) INCLUDE (DATE_INSERTED, DIAGNOSIS_CODE, STAFF_CODE, MOUTH_AREA, DENTURES_TEETH_CODES, SURFACE, EPISODE_DIAGNOSIS_ID)
GO

-- diagnosis code types
INSERT INTO dbo.DiagnosisCodeType ([Code], [Description], [ActiveStatus], [MigrationSourceId])
	SELECT sDiagnosisCategory.[Code], sDiagnosisCategory.[Description],
		CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END, sDiagnosisCategory.[Code]
	FROM dbo.DHS_DIAGNOSIS_CATEGORIES AS sDiagnosisCategory
	LEFT JOIN dbo.DiagnosisCodeType AS tDiagnosisCodeType ON tDiagnosisCodeType.[Code] COLLATE DATABASE_DEFAULT = sDiagnosisCategory.[Code]
	WHERE tDiagnosisCodeType.[Code] IS NULL


-- diagnosis code
INSERT INTO dbo.DiagnosisCode ([Code], [Description], [ActiveStatus], [DiagnosisTypeId], [MigrationSourceId])
	SELECT sDiagnosis.[CODE], sDiagnosis.[DESCRIPTION], CASE WHEN [IS_ACTIVE] = -1 THEN 0 /* active */ ELSE 2 /* inactive */ END,
		tDiagnosisCodeType.[Id], sDiagnosis.[CODE]
	FROM dbo.DHS_DIAGNOSIS AS sDiagnosis
	INNER JOIN dbo.DiagnosisCodeType AS tDiagnosisCodeType ON tDiagnosisCodeType.[Code] COLLATE DATABASE_DEFAULT = sDiagnosis.[CATEGORY_CODE]
	LEFT JOIN dbo.DiagnosisCode AS tDiagnosisCode ON tDiagnosisCode.[Code] COLLATE DATABASE_DEFAULT = sDiagnosis.[CODE]
	WHERE [ICD10_CODE] IS NOT NULL
		AND tDiagnosisCode.[Code] IS NULL


-- chart item diagnosis code
INSERT INTO dbo.ChartItemDiagnosisCode ([ChartItemId], [DiagnosisCodeId], [MappingRule], [MigrationSourceId])
	SELECT tChartItem.[Id], tDiagnosisCode.[Id], 2 /* eMappingRule.Prompt */, tChartitem.[Code]
	FROM dbo.ChartItem AS tChartItem
	INNER JOIN dbo.DiagnosisCode AS tDiagnosisCode ON tDiagnosisCode.[Code] = tChartItem.[Code]
	LEFT JOIN dbo.ChartItemDiagnosisCode AS tChartItemDiagnosisCode ON tChartItemDiagnosisCode.[MappingRule] = 2
		AND tChartItemDiagnosisCode.[ChartItemId] = tChartItem.[Id]
		AND tChartItemDiagnosisCode.[DiagnosisCodeId] = tDiagnosisCode.[Id]
	WHERE tChartItemDiagnosisCode.[ChartItemId] IS NULL

DROP INDEX IF EXISTS SaludMigration_Encounter_ix1 on Encounter
GO
CREATE INDEX SaludMigration_Encounter_ix1 on Encounter (EpisodeId, EncounterDate, ProviderId) INCLUDE (id)
GO

-- hard tissue charting (base charting)
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @encounterTypeId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.EncounterType WHERE [Description] = 'Migration')
DECLARE @workflowId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Workflow WHERE [Name] = 'Migration' AND [Deleted] = 0)
DECLARE @clinicId AS VARCHAR(11) = 'UDH'
DECLARE @SiteId int = dbo.fnSpark_GetSiteId()
DECLARE @SiteIdSuffix varchar(6) = RIGHT('00000' + cast(@siteId as varchar(5)),5) 

-- create temporary table to store all diagnosis data with pre-calculated values
CREATE TABLE #DiagnosisData (
    [DATE_INSERTED] DATETIME,
	[DateInsertedOffset] DATETIMEOFFSET,
	[DATE_REMOVED] DATETIME,
    [EpisodeId] UNIQUEIDENTIFIER,
    [ChartItemId] UNIQUEIDENTIFIER,
    [ProviderId] VARCHAR(31) collate database_default,
    [PatientId] VARCHAR(25) collate database_default,
	[ResultingChartToothState] int,
	[ResultingPerioToothState] int,
	ToothSurfaceId UNIQUEIDENTIFIER,
    [MouthArea] VARCHAR(6) collate database_default,
    [DenturesTeethCodes] VARCHAR(150) collate database_default,
    [Surface] VARCHAR(12) collate database_default,
	[AuthorisationInserted] int,
    [SaludId] INT,
    [EncounterDate] DATE
--    [RowNum] INT
)

-- insert all diagnosis data with calculated encounter date
;WITH GetMostRecentEpisode
AS
(	
	SELECT sEpisodeHeader.[HOSPITAL_NO], MAX(sEpisodeDiagnosis.[EPISODE_REF]) AS MostRecentEpisode, MAX(sEpisodeDiagnosis.[EPISODE_REF]) + ':01074:' + @SiteIdSuffix as EpisodeNumber
	FROM dbo.DHS_EPISODE_DIAGNOSIS AS sEpisodeDiagnosis
	INNER JOIN dbo.DHS_EPISODE_HEADER AS sEpisodeHeader ON sEpisodeDiagnosis.[EPISODE_REF] = sEpisodeHeader.[EPISODE_NO]
	WHERE sEpisodeDiagnosis.[DATE_REMOVED] IS NULL AND sEpisodeDiagnosis.[AUTHORISED_INSERTED] = -1
	GROUP BY sEpisodeHeader.[HOSPITAL_NO]
)
INSERT INTO #DiagnosisData
	SELECT 
		[DATE_INSERTED], 
		Tzdb.ConvertZone([DATE_INSERTED], @timezone, @timezone, 1, 1), 
		[DATE_REMOVED], 
		tEpisode.[Id], 
		tChartItem.[Id], 
		COALESCE([STAFF_CODE], 'MIGRATION'), 
		tEpisode.[PatientId],
		tChartItem.[ResultingChartToothState],
		tChartItem.[ResultingPerioToothState],
		case when SURFACE is not null then newId() end,
		[MOUTH_AREA], 
		[DENTURES_TEETH_CODES], 
		[SURFACE], 
		CAST([AUTHORISED_INSERTED] AS INT), 
		[EPISODE_DIAGNOSIS_ID], 
		CAST([DATE_INSERTED] AS DATE)
	FROM dbo.DHS_EPISODE_DIAGNOSIS AS sDiagnosis
	INNER JOIN GetMostRecentEpisode mr on sDiagnosis.EPISODE_REF = mr.MostRecentEpisode
	INNER JOIN dbo.Episode AS tEpisode On mr.EpisodeNumber = tEpisode.[EpisodeNumber]
	INNER JOIN dbo.ChartItem AS tChartItem ON tChartItem.[Code] = sDiagnosis.[DIAGNOSIS_CODE] and tChartItem.deleted = 0
	LEFT JOIN Tzdb.Migration mInserted on mInserted.SummerDate = cast(sDiagnosis.DATE_INSERTED as DATE)
	WHERE sDiagnosis.[DATE_REMOVED] IS NULL AND sDiagnosis.[AUTHORISED_INSERTED] = -1

-- create index on temporary table for better performance
CREATE INDEX IX_DiagnosisData_EpisodeDate ON #DiagnosisData ([EpisodeId], [EncounterDate], ProviderId)


-- create table for encounter lookups
CREATE TABLE #EncounterLookup (
    [EpisodeId] UNIQUEIDENTIFIER,
    [EncounterDate] DATE,
    [EncounterId] UNIQUEIDENTIFIER,
    [ProviderId] VARCHAR(10) collate database_default,
    [ClinicId] VARCHAR(10) collate database_default
)

INSERT INTO #EncounterLookup
		select dd.EpisodeId, dd.EncounterDate, min(en.Id) as EncounterId, dd.ProviderId, null
		from #DiagnosisData dd
		left join Encounter en on en.EpisodeId = dd.EpisodeId and cast(en.EncounterDate as date) = dd.EncounterDate and en.ProviderId = dd.ProviderId
		group by dd.EpisodeId, dd.EncounterDate, dd.ProviderId

CREATE INDEX IX_EncounterLookup ON #EncounterLookup (EpisodeId, EncounterId, EncounterDate, ProviderId) 

update el set el.ClinicId = e.ClinicId
from #EncounterLookup el
join Encounter e on e.id = el.EncounterId

DECLARE @InsertedEncounters TABLE
(
		Id uniqueidentifier,
		EpisodeId uniqueidentifier,
		EncounterDate DATETIMEOFFSET,
		ProviderId varchar(10),
		ClinicId varchar(10)
)
-- create missing encounters
INSERT INTO dbo.Encounter ([EncounterDate], [EncounterNumber], [Status], [AuthStatus], [EpisodeId],
		[EncounterTypeId], [ProviderId], [ClinicId], [WorkflowId], [UserId], [MigrationSource2Id])
		OUTPUT Inserted.Id, Inserted.EpisodeId, Inserted.EncounterDate, inserted.ProviderId, inserted.ClinicId into @InsertedEncounters
	
	SELECT Tzdb.ConvertZone(el.EncounterDate, @timezone, @timezone, 1, 1) as EncounterDate,
		1, -- will be re-numbered in a later migration
		1, -- eEncounterStatus.Closed
		0, -- eAuthorisationStatus.NotRequired
		el.EpisodeId,
		@encounterTypeId,
		el.ProviderId,
		@clinicId,
		@workflowId,
		'MIGRATION',
		row_number() over (order by EpisodeId, EncounterDate, ProviderId) as SaludId
		from #EncounterLookup el 
		where el.EncounterId is null

	UPDATE el set EncounterId = ie.Id, ClinicId = ie.ClinicId
	from #EncounterLookup el
	join @InsertedEncounters ie on el.EpisodeId = ie.EpisodeId and el.EncounterDate = cast(ie.EncounterDate as date) and el.ProviderId = ie.ProviderId
	where el.EncounterId is null

                      
DECLARE @ToothNotation nvarchar(100)
DECLARE @BuccalFacialRule nvarchar(100)
DECLARE @PalatalLingualRule nvarchar(100)

SELECT @ToothNotation = ToothNotation, @BuccalFacialRule = BuccalFacialRule, @PalatalLingualRule = PalatalLingualRule
FROM MigrationConfigurationItemsTempStore ts

INSERT INTO dbo.ChartPatientItem ( [CreatedDate], [Order], [Status], [DefaultDentition], 
		[DateCompleted], [DateCompletedEntered], [ChartModel], [EpisodeId],
		[EncounterPlannedId], [EncounterCompletedId], [ChartItemId], [ToothSurfaceId], [SurfacesText],
		[ToothText], [ProviderCompletedId], [ClinicCompletedId],
		[PatientId], [ChartDescription], [ChartItemCode], [ChartType], [GraphicType], [GraphicColour],
		[Pattern], [Characters], [GraphicSize], [GraphicLocation], [CanMoveGraphic], [CanRotateGraphic],
		[ShowBackgroundColour], [ShowBorder], [Orientation], [CanPlanOnPresentErupted],
		[CanPlanOnPresentUnerupted], [CanPlanOnAbsent], [CanCompleteOnPresentErupted],
		[CanCompleteOnPresentUnerupted], [CanCompleteOnAbsent], [AuthStatus], [Quantity], [MigrationSource2Id])

select
	dd.[DATE_INSERTED],
	0,
	2,
	0,
	CAST(dd.[DATE_INSERTED] AS DATE),
	dd.[DateInsertedOffset],
	0,
	dd.[EpisodeId],
	el.[EncounterId],
	el.[EncounterId],
	dd.[ChartItemId],
	dd.ToothSurfaceId, 
	CASE
		WHEN REPLACE(dd.[MouthArea],'X','') LIKE '[1-8][1-8]' and dd.Surface is not null
		THEN dbo.fnSaludMigration_GetMouthAreaSurface(REPLACE(dd.[MouthArea],'X',''), dd.[Surface], @ToothNotation,
				@BuccalFacialRule, @PalatalLingualRule)
		ELSE NULL end,
	CASE
		WHEN dd.[DenturesTeethCodes] IS NOT NULL THEN dbo.fnSaludMigration_GetToothText(dd.[DenturesTeethCodes])
		WHEN dd.[MouthArea] LIKE '[1-8][1-8]' OR dd.[MouthArea] LIKE 'X[1-8][1-8]' THEN REPLACE(dd.[MouthArea],'X','S') -- supernumerary teeth are prefixed with X in SE
		ELSE '' 	END,
	dd.[ProviderId],
	coalesce(el.ClinicId,@clinicId),
	dd.[PatientId],
	ci.Description,
	ci.Code,
	ci.Type, -- eChartItemType.ExistingCondition
	ci.GraphicType,
	ci.ChartColour,
	ci.Pattern,
	ci.Characters,
	ci.GraphicSize,
	ci.DefaultGraphicLocation,
	ci.CanMoveGraphic,
	ci.CanRotateGraphic,
	ci.ShowBackgroundColour,
	ci.ShowBorder,
	ci.GraphicOrientation,
	ci.CanPlanOnPresentErupted,
	ci.CanPlanOnPresentUnerupted,
	ci.CanPlanOnAbsent,
	ci.CanCompleteOnPresentErupted,
	ci.CanCompleteOnPresentUnerupted,
	ci.CanCompleteOnAbsent,
	2, -- eAuthorisationStatus.Complete
	1,
	dd.SaludId
from
#DiagnosisData dd
join #EncounterLookup el on dd.EpisodeId = el.EpisodeId and dd.EncounterDate = el.EncounterDate and dd.ProviderId = el.ProviderId
join ChartItem ci on dd.ChartItemId = ci.id and ci.deleted = 0 and ci.GraphicType <> 10

DROP INDEX IF EXISTS SaludMigration_ChartPatientItem_ix on ChartPatientItem 
CREATE NONCLUSTERED INDEX SaludMigration_ChartPatientItem_ix on ChartPatientItem (ChartType, MigrationSource2Id)

DROP INDEX IF EXISTS SaludMigration_DiagnosisData on #DiagnosisData
CREATE NONCLUSTERED INDEX SaludMigration_DiagnosisData on #DiagnosisData (SaludId)

-- create surfaces for items that need them
INSERT INTO dbo.ChartPatientItemSurface ([Id],[Distal], [Mesial], [Buccal], [PalatalLingual], [OcclusalIncisal],
		[DistoBuccal], [MesioBuccal], [DistoLingual], [MesioLingual], [OcclusoDistal], [OcclusoMesial],
		[BuccoCervical], [LinguoCervical], [MesialRoot], [DistalRoot], [BuccalRoot], [PalatalRoot],
		[DistoBuccalRoot], [MesioBuccalRoot], [MigrationSourceId])
	SELECT 
		cpi.ToothSurfaceId,
		CASE WHEN [SurfacesText] LIKE '%D%' THEN 1 ELSE 0 END, -- Distal
		CASE WHEN [SurfacesText] LIKE '%M%' THEN 1 ELSE 0 END, -- Mesial
		CASE WHEN [SurfacesText] LIKE '%B%' OR [SurfacesText] LIKE '%F%' OR [SurfacesText] LIKE '%V%' THEN 1 ELSE 0 END, -- Buccal
		CASE WHEN [SurfacesText] LIKE '%L%' OR [SurfacesText] LIKE '%P%' THEN 1 ELSE 0 END, -- PalatalLingual
		CASE WHEN [SurfacesText] LIKE '%O%' OR [SurfacesText] LIKE '%I%' THEN 1 ELSE 0 END, -- OcclusalIncisal
		CASE WHEN [SurfacesText] LIKE '%B%' OR [SurfacesText] LIKE '%F%'  OR [SurfacesText] LIKE '%V%'THEN 1 ELSE 0 END, -- DistoBuccal
		CASE WHEN [SurfacesText] LIKE '%B%' OR [SurfacesText] LIKE '%F%'  OR [SurfacesText] LIKE '%V%' THEN 1 ELSE 0 END, -- MesioBuccal
		CASE WHEN [SurfacesText] LIKE '%L%' OR [SurfacesText] LIKE '%P%'  THEN 1 ELSE 0 END, -- DistoLingual
		CASE WHEN [SurfacesText] LIKE '%L%' OR [SurfacesText] LIKE '%P%'  THEN 1 ELSE 0 END, -- MesioLingual
		CASE WHEN [SurfacesText] LIKE '%O%' OR [SurfacesText] LIKE '%I%'  THEN 1 ELSE 0 END, -- OcclusoDistal
		CASE WHEN [SurfacesText] LIKE '%O%' OR [SurfacesText] LIKE '%I%' THEN 1 ELSE 0 END, -- OcclusoMesial
		CASE WHEN [Surface] LIKE '%1%' THEN 1 ELSE 0 END, -- BuccoCervical
		CASE WHEN [Surface] LIKE '%2%' THEN 1 ELSE 0 END, -- LinguoCervical
		CASE WHEN [Surface] LIKE '%4%' THEN 1 ELSE 0 END, -- MesialRoot
		CASE WHEN [Surface] LIKE '%6%' THEN 1 ELSE 0 END, -- DistalRoot
		CASE WHEN [Surface] LIKE '%3%' AND [Surface] LIKE '%5%' THEN 1 ELSE 0 END, -- BuccalRoot
		CASE WHEN [Surface] LIKE '%4%' AND [Surface] LIKE '%6%' THEN 1 ELSE 0 END, -- PalatalRoot
		CASE WHEN [Surface] LIKE '%5%' THEN 1 ELSE 0 END, -- DistoBuccalRoot
		CASE WHEN [Surface] LIKE '%3%' THEN 1 ELSE 0 END, -- MesioBuccalRoot
		[MigrationSource2Id]
	FROM ChartPatientItem cpi
	join #DiagnosisData dd on cpi.MigrationSource2Id = dd.SaludId 
	WHERE cpi.ToothSurfaceId is not null and cpi.ChartType in (1,2)
	AND GraphicType <> 10


-- insert tooth data for items with teeth ranges
INSERT INTO dbo.ChartPatientItemTooth ([ChartPatientItemId], [ToothNumber], [MigrationSource1Id])
	SELECT 
		cpi.[Id],
		CAST(Split.a.value('.', 'VARCHAR(150)') AS INT),
		cpi.[MigrationSource2Id]
	FROM ChartPatientItem cpi
	JOIN #DiagnosisData dd on cpi.ChartType in (1, 2) and cpi.MigrationSource2Id = dd.SaludId
	CROSS APPLY (
		SELECT CAST('<X>' + REPLACE(dd.[DenturesTeethCodes], '|', '</X><X>') + '</X>' AS XML) AS String
		WHERE LEN(dd.[DenturesTeethCodes]) > 0
	) AS A 
	CROSS APPLY A.String.nodes('/X') AS Split(a)
	WHERE Split.a.value('.', 'VARCHAR(150)') != ''

-- insert tooth data for single teeth (but not supernumerary tooth records - this is done in a separate script)
INSERT INTO dbo.ChartPatientItemTooth ([ChartPatientItemId], [ToothNumber], [Supernumerary], [ChartToothState], [PerioToothState],
		[MigrationSource1Id])
	SELECT cpi.[Id], CAST([MouthArea] AS INT), 0, COALESCE([ResultingChartToothState], 0), COALESCE([ResultingPerioToothState], 0),
		[MigrationSource2Id]
	FROM ChartPatientItem cpi
	JOIN #DiagnosisData dd on  cpi.MigrationSource2Id = dd.SaludId
	WHERE ChartType in (1,2) AND [MouthArea] LIKE '[1-8][1-8]' and nullif(dd.DenturesTeethCodes,'') is null
		AND GraphicType <> 10


DROP TABLE #DiagnosisData
DROP TABLE #EncounterLookup

