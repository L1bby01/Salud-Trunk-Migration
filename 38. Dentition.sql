-- Dentition


-- note must only delete records from this migration, and not from the diagnosis migration

IF COL_LENGTH('dbo.ChartPatientItemTooth', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItemTooth ADD [MigrationSource1Id] INT DEFAULT NULL END
GO

DELETE tChartPatientItemTooth
	FROM dbo.ChartPatientItemTooth AS tChartPatientItemTooth
	INNER JOIN dbo.ChartPatientItem AS tChartPatientItem ON tChartPatientItemTooth.[ChartPatientItemId] = tChartPatientItem.[Id]
	WHERE tChartPatientItemTooth.[MigrationSource1Id] IS NOT NULL
		AND (tChartPatientItem.[DefaultDentition] = 1 OR tChartPatientItem.[GraphicType] = 10)	-- same condition as below
GO

IF COL_LENGTH('dbo.ChartPatientItem', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.ChartPatientItem ADD [MigrationSource1Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.ChartPatientItem WHERE [MigrationSource1Id] IS NOT NULL
	AND ([DefaultDentition] = 1 OR [GraphicType] = 10)	-- same condition as above
GO

----------------------------------------------------------------------------------------------------------

IF OBJECT_ID (N'dbo.fnSaludMigration_GetDentitionPattern', N'IF') IS NOT NULL
	DROP FUNCTION dbo.fnSaludMigration_GetDentitionPattern
GO

CREATE FUNCTION dbo.fnSaludMigration_GetDentitionPattern (
	@age INT)
RETURNS TABLE
AS
RETURN
(
	SELECT CAST(RIGHT([Tooth], 2) AS INT) AS [ToothNumber], [ToothStatus]
	FROM 
	(
		SELECT *
		FROM dbo.DefaultDentition
		WHERE ([AgeFrom] IS NOT NULL OR [AgeTo] IS NOT NULL)
			AND @age BETWEEN COALESCE([AgeFrom], 0) AND COALESCE([Ageto], 150)
	) a
	UNPIVOT
	(
		[ToothStatus] FOR [Tooth] IN ([Tn55], [Tn54], [Tn53], [Tn52], [Tn51], [Tn61], [Tn62], [Tn63], [Tn64], [Tn65], [Tn18], [Tn17], [Tn16], [Tn15], [Tn14], [Tn13], [Tn12], [Tn11], [Tn21], [Tn22], [Tn23], [Tn24], [Tn25], [Tn26], [Tn27], [Tn28], [Tn48], [Tn47], [Tn46], [Tn45], [Tn44], [Tn43], [Tn42], [Tn41], [Tn31], [Tn32], [Tn33], [Tn34], [Tn35], [Tn36], [Tn37], [Tn38], [Tn85], [Tn84], [Tn83], [Tn82], [Tn81], [Tn71], [Tn72], [Tn73], [Tn74], [Tn75])
	) unpvt
)
GO

----------------------------------------------------------------------------------------------------------

DECLARE @DentitionCodes TABLE (Id uniqueidentifier, Code nvarchar(20), Description nvarchar(256), GraphicType int, ChartColour nvarchar(32), DentitionStatus int)
Insert into @DentitionCodes 
select ci.Id, Code, Description, GraphicType, ChartColour, 
case 
	when GraphicType = 13 then 1
	when GraphicType = 14 then 3
	when GraphicType = 15 then 0
	when GraphicType = 16 then 2
	when GraphicType = 19 then 4 end
from ChartItem ci
where ci.graphictype in (13,14,15,16,19)

CREATE TABLE #PatientMinActivityDate 
(
	HOSPITAL_NO varchar(10) collate database_default,
	PatientId varchar(25) collate database_default, 
	dtBirth DATETIME, 
	DentitionDate DATETIME
)
INSERT INTO #PatientMinActivityDate
SELECT w.HOSPITAL_NO, d.RecordNum as PatientId, d.dtBirth, DATEADD(day,-1,MIN(ActivityDate)) as DentitionDate
FROM
(
	SELECT eh.HOSPITAL_NO, ts.DATE_INSERTED AS ActivityDate
		FROM DHS_EM_TREATMENT_STAGES ts
		JOIN DHS_EM_TREATMENT_PLANS tp ON tp.REFERENCE_NO = ts.TREATMENT_REF AND tp.DATE_REMOVED IS NULL
		JOIN DHS_EPISODE_HEADER eh ON tp.EPISODE_NO = eh.EPISODE_NO
		WHERE ts.DATE_REMOVED IS NULL
	UNION 
		SELECT eh.HOSPITAL_NO, ts.DATE_FINISHED
		FROM DHS_EM_TREATMENT_STAGES ts
		JOIN DHS_EM_TREATMENT_PLANS tp ON tp.REFERENCE_NO = ts.TREATMENT_REF and tp.DATE_REMOVED IS NULL
		JOIN DHS_EPISODE_HEADER eh ON tp.EPISODE_NO = eh.EPISODE_NO
		WHERE ts.DATE_REMOVED IS NULL
	UNION
		SELECT eh.HOSPITAL_NO, tp.DATE_INSERTED
		FROM DHS_EM_TREATMENT_PLANS tp
		JOIN DHS_EPISODE_HEADER eh ON tp.EPISODE_NO = eh.EPISODE_NO
		WHERE tp.DATE_REMOVED IS NULL
	UNION
		SELECT eh.HOSPITAL_NO, tp.DATE_FINISHED
		FROM DHS_EM_TREATMENT_PLANS tp
		JOIN DHS_EPISODE_HEADER eh ON tp.EPISODE_NO = eh.EPISODE_NO
		WHERE tp.DATE_REMOVED IS NULL
	UNION 
		SELECT eh.HOSPITAL_NO, ed.DATE_INSERTED
		FROM DHS_EPISODE_DIAGNOSIS ed
		JOIN DHS_EPISODE_HEADER eh ON ed.EPISODE_REF = eh.EPISODE_NO 
		WHERE ed.DATE_REMOVED IS NULL
	UNION
		SELECT eh.HOSPITAL_NO, rc.DATE_INSERTED
		FROM DHS_RESTO_CHART_TOOTH_STATUS rc
		JOIN DHS_EPISODE_HEADER eh ON rc.EPISODE_REF = eh.EPISODE_NO 
		WHERE rc.DATE_REMOVED IS NULL
) w
JOIN DEBTOR4 d ON d.code = w.HOSPITAL_NO
GROUP BY w.HOSPITAL_NO, d.recordnum, d.dtBirth

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
/*
; With MostRecentRestoChart
as
(
select eh.HOSPITAL_NO, d.dtBirth, max(cs.CHART_REF) as ChartRef 
	from DHS_CHARTING_SUMMARY cs
	join DHS_EPISODE_HEADER eh ON eh.EPISODE_NO = cs.EPISODE_REF
	join debtor4 d on d.code COLLATE DATABASE_DEFAULT = eh.HOSPITAL_NO
	where CHART_TYPE = 'RES-A' and exists (select 1 from DHS_RESTO_CHART_TOOTH_STATUS where DATE_REMOVED is null and AUTHORISED_INSERTED = -1 and CHART_REF = cs.CHART_REF)
	group by eh.HOSPITAL_NO,d.dtBirth
),
MostRecentDiagnosisEpisode
as
(	
	select eh.HOSPITAL_NO, d.dtBirth, max(ed.EPISODE_REF) as MostRecentEpisode
		from DHS_EPISODE_DIAGNOSIS ed
		join DHS_EPISODE_HEADER eh on ed.EPISODE_REF = eh.EPISODE_NO
		join debtor4 d on d.code COLLATE DATABASE_DEFAULT = eh.HOSPITAL_NO
		where ed.DATE_REMOVED is null and ed.AUTHORISED_INSERTED = -1
		group by eh.HOSPITAL_NO,d.dtBirth
),
EarliestTreatment as 
(
	select eh.hospital_no, dtBirth, 
		MIN(case when ts.DATE_INSERTED<= tp.DATE_INSERTED then ts.DATE_INSERTED else tp.DATE_INSERTED end) as EarliestTx
		from DHS_EM_TREATMENT_PLANS tp
		join DHS_EM_TREATMENT_STAGES ts on ts.TREATMENT_REF = tp.REFERENCE_NO and ts.DATE_REMOVED is null
		join DHS_EPISODE_HEADER eh on tp.EPISODE_NO = eh.EPISODE_NO
		join DEBTOR4 d on eh.HOSPITAL_NO = d.code COLLATE DATABASE_DEFAULT and d.Deleted = 0
		where tp.DATE_REMOVED is null
		group by eh.HOSPITAL_NO, d.dtBirth
)
*/
select	Pats.HOSPITAL_NO, Pats.PatientId, CAST(Pats.DentitionDate AS DATE) as DentitionDate, 
		Tzdb.ConvertZone(Pats.DentitionDate,@timezone, @timezone, 1, 1) as ChartDateTimeOffset,
		coalesce(dbo.fnSpark_PatientAge(Pats.dtBirth, null, Pats.DentitionDate),30) as PatientAge
INTO #PatientsNeedDentition
FROM #PatientMinActivityDate Pats

 ;with RestoChartToMigrate
as
(
select d.Recordnum as PatientId, max(cs.CHART_REF) as ChartRef 
	from DHS_CHARTING_SUMMARY cs
	join DHS_EPISODE_HEADER eh ON eh.EPISODE_NO = cs.EPISODE_REF
	join debtor4 d on d.code COLLATE DATABASE_DEFAULT = eh.HOSPITAL_NO
	where CHART_TYPE = 'RES-A' and exists (select 1 from DHS_RESTO_CHART_TOOTH_STATUS where DATE_REMOVED is null and AUTHORISED_INSERTED = -1 and CHART_REF = cs.CHART_REF)
	group by eh.HOSPITAL_NO, d.RecordNum
)
	select 
		pr.PatientId,
		rc.TOOTH_NO,
		CASE
			WHEN rc.TOOTH_TYPE = '0' THEN 1 /* DentitionState.Unerupted */
			WHEN rc.TOOTH_TYPE IN ('1', '2', '3') THEN 0 /* DentitionState.Erupted */
			WHEN rc.TOOTH_TYPE = '4' THEN 4 /* DentitionState.Missing */
			WHEN rc.TOOTH_TYPE = '5' THEN 3 /* DentitionState.PartiallyErupted */
		END AS DentitionState,
		CAST(REPLACE(rc.[TOOTH_NO], 'X', '') AS INT) AS ToothNumberNoSupernumerary,
        CASE WHEN rc.[TOOTH_NO] LIKE 'X%' THEN 1 ELSE 0 END AS IsSupernumerary,
		rc.RESTO_CHART_TOOTH_STATUS_ID AS SaludId
	into #TempToothData 
	from DHS_RESTO_CHART_TOOTH_STATUS rc 
	join RestoChartToMigrate pr on pr.ChartRef = rc.CHART_REF 
	join DHS_CHARTING_SUMMARY cs on cs.CHART_REF = rc.CHART_REF
	where
	    ((rc.[TOOTH_NO] LIKE 'X%' AND rc.[TOOTH_TYPE] IN (3, 5)) OR (rc.[TOOTH_NO] NOT LIKE 'X%' AND rc.[TOOTH_TYPE] BETWEEN 0 AND 5))
		AND rc.DATE_REMOVED is null
        AND rc.[AUTHORISED_INSERTED] = -1

CREATE INDEX IX_TempPatientRestoCharts ON #TempToothData (PatientId, ToothNumberNoSuperNumerary, IsSupernumerary) include(DentitionState, SaludId);

-- Create default dentition for all patients at once using a cross apply
select
	Newid() as ChartPatientItemId,
	pr.PatientId, 
	dp.ToothNumber,
	pr.DentitionDate, 
	pr.ChartDateTimeOffset,
	Coalesce(tt.SaludId,0) as  SaludId,
	Coalesce(tt.DentitionState, dp.ToothStatus) as Dentition
into #AllPatientDentition
from #PatientsNeedDentition pr
cross apply (select ToothNumber, ToothStatus from dbo.fnSaludMigration_GetDentitionPattern(pr.PatientAge)) dp
left join #TempToothData tt on tt.PatientId = pr.PatientId AND tt.ToothNumberNoSupernumerary = dp.ToothNumber and tt.IsSupernumerary = 0

CREATE INDEX IX_AllPatientDentition ON #AllPatientDentition (Dentition) include(PatientId, ToothNumber, DentitionDate, SaludId, ChartPatientItemId);

-- Bulk insert all dentition records at once
INSERT INTO dbo.ChartPatientItem ([Id], [Order], [Status], [DefaultDentition], [DatePlanned], [DateCompleted], [DatePlannedEntered],
		[DateCompletedEntered], [ChartModel], [PatientId], [ToothText], [ChartDescription], [Dentition], [ChartItemId],
		[ChartItemCode], [ChartType], [GraphicType], [GraphicColour], [Quantity], [MigrationSource1Id])
	SELECT 
		pd.ChartPatientItemId,
		0 AS [Order],
		2 AS [Status], /* ePatientItemStatus.Completed */
		1 AS [DefaultDentition],
		DentitionDate AS [DatePlanned],
		DentitionDate AS [DateCompleted],
		ChartDateTimeOffset AS [DatePlannedEntered],
		ChartDateTimeOffset AS [DateCompletedEntered],
		0 AS [ChartModel], /* enumChartModel.Patient */
		pd.PatientId,
		CAST(pd.ToothNumber AS NVARCHAR(10)) AS [ToothText],
		dc.Description as ChartDescription,
		pd.Dentition,
		dc.Id as ChartItemId,
		dc.code as ChartItemCode, 
		3 as ChartType,
		dc.GraphicType,
		dc.ChartColour as GraphicColour,
		1 AS [Quantity],
		pd.SaludId AS [MigrationSourceId]
	FROM #AllPatientDentition pd 
	JOIN @DentitionCodes dc on pd.Dentition = dc.DentitionStatus

-- Bulk insert all tooth records at once
INSERT INTO dbo.ChartPatientItemTooth ([ChartPatientItemId], [ToothNumber], [Supernumerary], [ChartToothState], [PerioToothState], [MigrationSource1Id])
	SELECT 
		pd.[ChartPatientItemId],
		pd.ToothNumber,
		0 AS [Supernumerary],
		CASE
			WHEN pd.Dentition IN (0, 3) THEN 1 /* eChartItemResultingToothState.AllPresent */
			ELSE 2 /* eChartItemResultingToothState.AllAbsent */
		END AS [ChartToothState],
		CASE
			WHEN pd.Dentition = 0 THEN 1 /* eChartItemResultingToothState.AllPresent */
			ELSE 2 /* eChartItemResultingToothState.AllAbsent */
		END AS [PerioToothState],
		pd.SaludId
	FROM #AllPatientDentition pd

 
DROP TABLE #AllPatientDentition

DROP TABLE #PatientMinActivityDate
DROP TABLE #PatientsNeedDentition
DROP TABLE #TempToothData
