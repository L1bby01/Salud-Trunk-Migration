-- Treatment Visits


IF COL_LENGTH('dbo.CourseOfTreatmentVisit', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.CourseOfTreatmentVisit ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.CourseOfTreatmentVisit WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.Encounter', 'MigrationSource4Id') IS NULL BEGIN ALTER TABLE dbo.Encounter ADD [MigrationSource4Id] VARCHAR(32) DEFAULT NULL END
GO
DELETE FROM dbo.Encounter WHERE [MigrationSource4Id] IS NOT NULL
GO

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @WorkFlowId UNIQUEIDENTIFIER = (SELECT TOP 1 Id FROM Workflow WHERE Name= 'Migration')
declare @EncounterTypeId uniqueidentifier = (select id from encounterType where Description = 'Migration')

select TXCOURSE_REF, VisitDate, max(ISNULL(ProviderId,'')) as ProviderId 
	into #PotentialVisits
	from
	(
	select tx.TXCOURSE_REF, cast(tx.DATE_FINISHED AS DATE) as VisitDate, d.code as ProviderId
	from DHS_EM_TREATMENT_PLANS tx
	join DHS_EM_TREATMENT_STAGES ts on tx.REFERENCE_NO = ts.TREATMENT_REF and ts.DATE_REMOVED is null
	left join DENTIST4 d on tx.INSERTED_BY = d.code COLLATE DATABASE_DEFAULT
	where tx.DATE_REMOVED is null
	union
	select tx.TXCOURSE_REF, cast(tx.DATE_INSERTED AS DATE), d.code as ProviderId
	from DHS_EM_TREATMENT_PLANS tx
	join DHS_EM_TREATMENT_STAGES ts on tx.REFERENCE_NO = ts.TREATMENT_REF and ts.DATE_REMOVED is null
	left join DENTIST4 d on tx.INSERTED_BY = d.code COLLATE DATABASE_DEFAULT
	where tx.DATE_REMOVED is null
	union
	select tx.TXCOURSE_REF, cast(ts.DATE_FINISHED AS DATE), d.code as ProviderId
	from DHS_EM_TREATMENT_PLANS tx
	join DHS_EM_TREATMENT_STAGES ts on tx.REFERENCE_NO = ts.TREATMENT_REF and ts.DATE_REMOVED is null
	left join DENTIST4 d on coalesce(ts.OPERATOR1, ts.OPERATOR2) = d.code COLLATE DATABASE_DEFAULT
	where tx.DATE_REMOVED is null
	union                 
	select tx.TXCOURSE_REF, cast(ts.DATE_INSERTED AS DATE),d.code 
	from DHS_EM_TREATMENT_PLANS tx
	join DHS_EM_TREATMENT_STAGES ts on tx.REFERENCE_NO = ts.TREATMENT_REF and ts.DATE_REMOVED is null
	left join DENTIST4 d on coalesce(ts.OPERATOR1, ts.OPERATOR2) = d.code COLLATE DATABASE_DEFAULT
	where tx.DATE_REMOVED is null) p
	where visitDate is not null
	group by TXCOURSE_REF, VisitDate

-- Add encounters for all potential visit records if there is not already an encounter that matches the potential visit

insert into dbo.Encounter (EpisodeId, EncounterDate, ProviderId, ClinicId, EncounterNumber, Status, AuthStatus, GradingStatus,
		EncounterTypeId, UserId, WorkflowId, [MigrationSource4Id])
	select ct.EpisodeId, 
		case when VisitDate is not null then cast(VisitDate as datetimeoffset) else ct.COTDate end,
		coalesce(nullif(pv.ProviderId,''),'MIGRATION') as ProviderId, 
		'UDH',
		1 /*temporary*/, 1, 0, 0, @EncounterTypeId,
		'MIGRATION',
		@WorkFlowId,
		pv.[TXCOURSE_REF] + ',' + CAST(pv.[VisitDate] AS VARCHAR(10)) + ',' + pv.[ProviderId] COLLATE DATABASE_DEFAULT
	from #PotentialVisits pv
	join ChangedCOTNumbers cc on pv.TXCOURSE_REF = cc.TXCOURSE_REF
	join CourseOfTreatment ct on left(ct.COTNumber,10) COLLATE DATABASE_DEFAULT = cc.NEW_TXCOURSE_REF
	outer apply (select top 1 Id, EpisodeId, EncounterDate from  Encounter e where  e.EpisodeId = ct.EpisodeId 
		and cast(e.encounterdate as date) = pv.VisitDate and e.ProviderId = pv.ProviderId order by e.EncounterDate) w
	where VisitDate is not null and w.id is null

-- Renumber Encounters
update e2 set EncounterNumber = w.EncounterNumber
	from Encounter e2
	join (
		select 
		row_number() over (Partition by e.episodeId order by e.encounterdate, e.id) as EncounterNumber,
		e.id
		from Encounter e) w on e2.id = w.id
 
-- Add Course of Treatment Visit records for all distinct dates in the treatment history
insert  into CourseOfTreatmentVisit (CreatedDate, [Order], [Description], CourseOfTreatmentId, EpisodeId, EncounterId, ProviderId, MigrationSourceId)
	select 
		Tzdb.ConvertZone(pv.VisitDate, @timezone, @timezone, 1, 1),
		row_number() over (partition by ct.id order by w.EncounterDate),
		'Appointment ' + cast(row_number() over (partition by ct.id order by w.EncounterDate) as varchar(10)),
		ct.id,
		ct.EpisodeId,
		w.id,
		coalesce(pv.ProviderId,'MIGRATION'),
		row_number() over (partition by ct.id order by w.EncounterDate)
	from #PotentialVisits pv
	join ChangedCOTNumbers cc on pv.TXCOURSE_REF = cc.TXCOURSE_REF
	join CourseOfTreatment ct on left(ct.COTNumber,10) COLLATE DATABASE_DEFAULT = cc.NEW_TXCOURSE_REF
	cross apply (select top 1 Id, EpisodeId, EncounterDate, EncounterNumber from  Encounter e where  e.EpisodeId = ct.EpisodeId and cast(e.encounterdate as date) = pv.VisitDate order by e.EncounterDate) w

drop table #PotentialVisits
