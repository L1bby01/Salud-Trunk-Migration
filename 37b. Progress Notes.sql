--Titanium Authorised Sql140
-- Progress Notes (Combined)


IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource1Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource1Id] IS NOT NULL
GO

DROP INDEX IF EXISTS [Migration_Episode_IX1] ON [dbo].[Episode]
GO

IF COL_LENGTH('dbo.DHS_EPISODE_PNOTES', 'DATE_REMOVED') IS NULL
	alter table DHS_EPISODE_PNOTES ADD DATE_REMOVED DATETIME null
IF COL_LENGTH('dbo.DHS_EPISODE_PNOTES', 'PNOTE_EPISODE_NOTES_ID') IS NULL
    alter table DHS_EPISODE_PNOTES ADD PNOTE_EPISODE_NOTES_ID int null
IF COL_LENGTH('dbo.DHS_EPISODE_PNOTE_DETAILS', 'DATE_REMOVED') IS NULL
	alter table DHS_EPISODE_PNOTE_DETAILS ADD DATE_REMOVED DATETIME null
GO


CREATE NONCLUSTERED INDEX [Migration_Episode_IX1] ON [dbo].[Episode]
(
	[Id] ASC
)
INCLUDE([EpisodeNumber]) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) 
GO

select eh.EPISODE_NO collate database_default as EPISODE_NO , e.id as EpisodeId
into #MigratedEpisodes
from DHS_EPISODE_HEADER eh
join Episode e on left(e.EpisodeNumber,10) COLLATE DATABASE_DEFAULT = eh.EPISODE_NO

CREATE NONCLUSTERED INDEX [Migration_Episodes_IX1] ON #MigratedEpisodes
(
	Episode_no ASC
)
INCLUDE(EpisodeId) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) 
GO


CREATE TABLE #TempProgressNoteSummary 
(
		[HOSPITAL_NO] VARCHAR(10)  collate database_default NULL, 
		[Date] DATETIMEOFFSET NULL,
		ProviderId VARCHAR(10) collate database_default NULL , 
		ClinicId VARCHAR(11) collate database_default NULL, 
		TREATMENT_REF VARCHAR(10) collate database_default, 
		STAGE_CODE NVARCHAR(10) collate database_default,  
		[answer] NVARCHAR(MAX) collate database_default NULL, 
		[appt_number] VARCHAR(10) collate database_default NOT NULL, 
		DISPLAY_ORDER VARCHAR(1000) collate database_default, 
		[MigrationSource1Id] VARCHAR(10) collate database_default, 
		EpisodeId UNIQUEIDENTIFIER) 
GO

-- ES Unnecessary columns and related joins removed. EpisodeId, EncounterId and uidApptId added so that unnecessary new enounters are not inserted in Part 2.
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @TimezoneId INT = (SELECT Id FROM Tzdb.Zones AS z WHERE z.[Name] = @timezone)

; with cteHierarchy
as
(
select
	pq.PNOTE_QUESTIONS_ID,
	pq.DESCRIPTION as Question,
	pq.QUESTION_TYPE, 
	pq.PARENT_ANSWER_ID,
	pa.PNOTE_ANSWERS_ID,
	pa.DESCRIPTION as Answer,
	1 as Level,
	cast('/'  + COALESCE(cast(pq.PNOTE_QUESTIONS_ID as varchar(6)),'NULL') + '/' 
	+  right('000000' + cast(pq.DISPLAY_ORDER as varchar(6)),6) as VARCHAR(1000)) as HierarchicalPath
from DHS_PNOTE_ANSWERS pa
join DHS_PNOTE_QUESTIONS pq ON pa.PNOTE_QUESTIONS_ID = pq.PNOTE_QUESTIONS_ID
join DHS_PNOTE_QUESTIONS_ASK_PER pqa on pq.ASK_PER_ID = pqa.PNOTE_QUESTIONS_ASK_PER_ID
where pq.PARENT_ANSWER_ID is null 
UNION ALL
select  
	pq.PNOTE_QUESTIONS_ID,
	pq.DESCRIPTION as Question,
	pq.QUESTION_TYPE, 
	pq.PARENT_ANSWER_ID,
	pa.PNOTE_ANSWERS_ID,
	pa.DESCRIPTION as Answer,
	h.Level + 1 as Level,
	cast(h.HierarchicalPath + '/' + COALESCE(CAST(pq.PNOTE_QUESTIONS_ID AS VARCHAR(6)),'NULL') 
		+ '/' + right('000000' + cast(pq.DISPLAY_ORDER as varchar(6)),6)  as VARCHAR(1000))
from DHS_PNOTE_ANSWERS pa
join DHS_PNOTE_QUESTIONS pq ON pa.PNOTE_QUESTIONS_ID = pq.PNOTE_QUESTIONS_ID 
join DHS_PNOTE_QUESTIONS_ASK_PER pqa on pq.ASK_PER_ID = pqa.PNOTE_QUESTIONS_ASK_PER_ID
join cteHierarchy h on pq.PARENT_ANSWER_ID = h.PNOTE_ANSWERS_ID
)
INSERT INTO #TempProgressNoteSummary
SELECT
	HOSPITAL_NO, 
	TODATETIMEOFFSET(CAST([clinic_date] AS DATETIME) + CONVERT(DATETIME, '1900-01-01 ' + ISNULL([appointment_time], '')), 
	CONCAT(CASE WHEN i.[OffsetMinutes] < 0 THEN '-' ELSE '+' END, 
		   CASE WHEN ABS(i.[OffsetMinutes]) < 600 THEN '0' ELSE '' END, ABS(i.[OffsetMinutes]) / 60, ':00')) AS 'DATE',
	ProviderId,
	ClinicId, 
	TREATMENT_REF,
	TREATMENT_STAGE_CODE,
	CASE WHEN [question_type] = 'HD' THEN '<strong>' + question + '</strong>' 
			WHEN TREATMENT_STAGE_CODE IS NULL or [Level] <> 1 THEN Question + ': ' + [answer]
			ELSE TREATMENT_STAGE_CODE + ' - ' + Question + ': ' + [answer]
		END AS ANSWER,
	appt_number,
	HierarchicalPath,
	cast(APPOINTMENT_PNOTE_ID as varchar(10)),
	EpisodeId
FROM
(
	SELECT
	apa.APPOINTMENT_PNOTE_ID,
	a.HOSPITAL_NO,
	a.APPT_NUMBER,
	a.EPISODE_NO,
	e.Id as EpisodeId,
	c.CLINIC_DATE, 
	CASE WHEN a.STATUS = 'A' THEN TIME_START_SEEN ELSE TIME_START_TO_SEE END as Appointment_Time,
	s.STAFF_CODE as ProviderId,
	c.LOCATION as ClinicId,
	apa.PNOTE_QUESTIONS_ID,
	apa.PNOTE_ANSWERS_ID,
	apa.PNOTE_APPOINTMENT_PNOTE_ANS_ID,
	h.Question_type,
	h.Question, 
	h.[Level],
	case when h.question_type = 'YN' then h.Answer else apa.ANSWER_TEXT end AS ANSWER,
	h.HierarchicalPath, coalesce(ts.TREATMENT_REF, g.TREATMENT_REF) as TREATMENT_REF, 
	coalesce(atp.TXSTAGE_CODE, g.TXSTAGE_CODE) as TREATMENT_STAGE_CODE--, tss.STAGE_DESCRIPTION

	from DHS_APPOINTMENT_PNOTE apn
	join DHS_APPOINTMENTS a on apn.APPOINTMENTS_CODE = a.APPT_NUMBER
	JOIN DHS_CLINICS c on a.CLINIC_CODE = c.CLINIC_CODE
	join DHS_STAFF s on s.STAFF_CODE = case when a.STATUS = 'a' then a.OPERATOR1_SEEN else a.OPERATOR1_TO_SEE end
	JOIN DHS_STAFF sa on sa.STAFF_CODE = apn.AUTHORISED_BY
	join Episode e on a.EPISODE_NO = LEFT(e.EpisodeNumber,10)
	JOIN DHS_APPOINTMENT_PNOTE_ANSWERS apa on apa.APPOINTMENT_PNOTE_ID = apn.APPOINTMENT_PNOTE_ID and apa.DATE_REMOVED is null
	left join DHS_APPT_TX_POST atp on atp.APPT_NUMBER = a.APPT_NUMBER and atp.TREATMENT_REF = apa.TREATMENT_REF 
	left join DHS_EM_TREATMENT_PLANS tp on tp.REFERENCE_NO = apa.TREATMENT_REF and tp.DATE_REMOVED is null
	left join DHS_EM_TREATMENT_STAGES ts on ts.TREATMENT_REF = tp.REFERENCE_NO and ts.DATE_REMOVED is null and ts.STAGE_CODE = atp.TXSTAGE_CODE
	left join DHS_TREATMENT_STAGES tss on tss.STAGE_CODE = atp.TXSTAGE_CODE
	JOIN (SELECT MAX(PNOTE_APPOINTMENT_PNOTE_ANS_ID) AS PN_APP_PNOTE_ANS_ID
			FROM dbo.DHS_APPOINTMENT_PNOTE_ANSWERS AS apnote2
			INNER JOIN dbo.DHS_APPOINTMENT_PNOTE ON apnote2.[APPOINTMENT_PNOTE_ID] = dhs_appointment_pnote.[APPOINTMENT_PNOTE_ID]
	JOIN DHS_APPOINTMENTS appt ON appt.[APPT_NUMBER] = dhs_appointment_pnote.[APPOINTMENTS_CODE] 
	WHERE apnote2.DATE_REMOVED is null
	GROUP BY apnote2.[APPOINTMENT_PNOTE_ID], [PNOTE_QUESTIONS_ID], [PNOTE_ANSWERS_ID]) latest 		
	ON apa.PNOTE_APPOINTMENT_PNOTE_ANS_ID = latest.PN_APP_PNOTE_ANS_ID 
	outer apply
	(
		select top 1 apa2.APPOINTMENT_PNOTE_ID, apa2.TREATMENT_REF, TXSTAGE_CODE 
		from DHS_APPOINTMENT_PNOTE_ANSWERS apa2
		JOIN DHS_APPOINTMENT_PNOTE ap2 on ap2.APPOINTMENT_PNOTE_ID = apa2.APPOINTMENT_PNOTE_ID
		join DHS_APPT_TX_POST atp2 on atp2.APPT_NUMBER = ap2.APPOINTMENTS_CODE and atp2.TREATMENT_REF = apa2.TREATMENT_REF
			and atp2.TXSTAGE_CODE is not null
		where apa2.APPOINTMENT_PNOTE_ID = apa.APPOINTMENT_PNOTE_ID and apa2.TREATMENT_REF is not null and apa2.DATE_REMOVED is null
		order by apa2.DATE_RECORDED desc
	) g
	JOIN cteHierarchy h on h.PNOTE_ANSWERS_ID = apa.PNOTE_ANSWERS_ID and h.PNOTE_QUESTIONS_ID = apa.PNOTE_QUESTIONS_ID
	) q
	LEFT JOIN Tzdb.Intervals i ON i.ZoneId = @TimezoneId AND [CLINIC_DATE] BETWEEN i.[LocalStart] AND i.[LocalEnd]

INSERT INTO #TempProgressNoteSummary
	SELECT 
		a.HOSPITAL_NO,
		Tzdb.ConvertZone(CAST(CAST(c.[clinic_date] AS DATETIME) + CAST(CAST(a.[TIME_START_TO_SEE] AS TIME) AS DATETIME) AS DATETIME), @timezone, @timezone,1,1) AS 'DATE',
		a.[OPERATOR1_SEEN] AS ProviderId, 
		c.LOCATION as ClinicId,
		ts.TREATMENT_REF,
		TXSTAGE_CODE,
		CASE
			WHEN ap.TXSTAGE_CODE  IS NULL THEN pd.[DESCRIPTION] + ': ' + [answer]
			ELSE ap.TXSTAGE_CODE + ': ' + [answer]
		END AS ANSWER,
		a.[APPT_NUMBER],
		cast(right('000000' + cast(ts.DISPLAY_ORDER as varchar(6)),6) as VARCHAR(1000)) as DISPLAY_ORDER,
		ep.INTERNAL_PNOTE_NO as [MigrationSource1Id], e.id
		
	from [dbo].[DHS_EPISODE_PNOTES] ep 
	join DHS_APPOINTMENTS a on a.APPT_NUMBER = ep.APPOINTMENT_NO and a.EPISODE_NO = ep.EPISODE_NO
	join DHS_APPT_TX_POST ap on ap.TREATMENT_REF = ep.TREATMENT_REF and  ap.APPT_NUMBER = a.APPT_NUMBER
							and ap.EP_REFERENCE = ep.EPISODE_NO and ap.TXSTAGE_CODE = ep.STAGE_CODE 
	join DHS_EM_TREATMENT_PLANS tp on tp.REFERENCE_NO = ap.TREATMENT_REF AND tp.[DATE_REMOVED] IS NULL
	join DHS_EM_TREATMENT_STAGES ts on ts.TREATMENT_REF = tp.REFERENCE_NO and ts.DATE_REMOVED is null
									AND ts.STAGE_CODE = ap.TXSTAGE_CODE and ts.DISPLAY_ORDER is not null
	join DHS_TREATMENT_STAGES tst on tst.STAGE_CODE = ap.TXSTAGE_CODE 
	join DHS_CLINICS c on a.CLINIC_CODE = c.CLINIC_CODE and c.CLINIC_DATE < '2030-04-01'
	join DHS_LOCATIONS loc on c.LOCATION = loc.LOCATION_CODE
	JOIN DHS_EPISODE_PNOTE_DETAILS epd on epd.INTERNAL_PNOTE_NO = ep.INTERNAL_PNOTE_NO 
										and epd.[ANSWER] IS NOT NULL AND LEN(epd.[answer]) > 0
	join DHS_PNOTE_DETAILS pd on pd.PNOTE_QUESTION_NO = epd.QUESTION_NO and pd.PNOTE_DEF_CODE = ep.PNOTE_DEF_CODE 
	join Episode e on a.EPISODE_NO = left(e.EpisodeNumber,10)
	where ep.DATE_REMOVED is null 

DROP TABLE #MigratedEpisodes

CREATE NONCLUSTERED INDEX TempProgressNoteSummary_IX1 ON #TempProgressNoteSummary
	(
		[EpisodeId],
		[Date] DESC
	)
	INCLUDE (ProviderId,ClinicId, TREATMENT_REF, STAGE_CODE) WITH (PAD_INDEX = OFF, STATISTICS_NORECOMPUTE = OFF, SORT_IN_TEMPDB = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS = ON, ALLOW_PAGE_LOCKS = ON, OPTIMIZE_FOR_SEQUENTIAL_KEY = OFF) ON [PRIMARY]
GO


select
NEWID() as ClinicalNoteTextId, ws3.PatientId, hospital_no, ws3.EpisodeId, [Date], ws3.ProviderId, 
ws3.clinicId, ws3.MigrationSource1Id, TREATMENT_REF,STAGE_CODE,
'<p>' + ct + '</p>' as ClinicalText
into #ClinicalNoteStaging
from
(
	select
		d.recordnum as PatientId, pns.hospital_no, pns.EpisodeId, pns.[date], pns.ProviderId, pns.ClinicId, pns.MigrationSource1Id, pns.TREATMENT_REF,pns.STAGE_CODE,
		STRING_AGG(CONVERT(NVARCHAR(MAX),answer),'</p><p>') within group (order by pns.display_order) as ct
	from #TempProgressNoteSummary pns
	join debtor4 d on d.code = pns.hospital_no 
	where pns.episodeid is not null
	group by d.recordnum, pns.hospital_no, pns.EpisodeId,  pns.[date], pns.ProviderId, pns.ClinicId,  pns.MigrationSource1Id, pns.TREATMENT_REF,pns.STAGE_CODE
) ws3

Insert into PatientClinicalNoteText (Id, ClinicalNoteText)
	select 
	ClinicalNoteTextId, ClinicalText
	from #ClinicalNoteStaging

Insert into PatientClinicalNote (PatientId, EpisodeId, EncounterId, Status, PatientClinicalNoteTextId, DateEntered, 
		ProviderId, ClinicId, Attached, ContextualReferenceId, ContextualDetail, CreatedDate, AuthStatus, MigrationSource1Id)
select 
	cs.PatientId, 
	cs.EpisodeId, 
	coalesce(cpi.EncounterCompletedId, cpi.EncounterPlannedId),
	1 /* Confirmed */,
	ClinicalNoteTextId,
	[Date],
	ProviderId,
	ClinicId,
    case when cpi.Id is not null then 1 else 0 end,
	cpi.Id,
	case when cpi.Id is not null then 2 else 0 end,
	[Date],
	0,
	MigrationSource1Id
from #ClinicalNoteStaging cs
left join ChartPatientItem cpi on cpi.MigrationSource3Id = cs.TREATMENT_REF and cpi.ChartItemCode = cs.STAGE_CODE

drop table #TempProgressNoteSummary
drop table #ClinicalNoteStaging


