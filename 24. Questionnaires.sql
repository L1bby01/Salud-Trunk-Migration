--Titanium Authorised Sql140
-- Questionnaires

IF COL_LENGTH('dbo.PatientClinicalNote', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PatientClinicalNote ADD [MigrationSource2Id] VARCHAR(25) DEFAULT NULL END
GO
DELETE FROM dbo.PatientClinicalNote WHERE [MigrationSource2Id] IS NOT NULL
GO

CREATE TABLE #QuestionnaireHierarchies
(
	QUERY_GROUP	VARCHAR(4) collate database_default, 
	QUERY_TYPE VARCHAR(5) collate database_default, 
	CODE VARCHAR(5) collate database_default, 
	DESCRIPTION NVARCHAR(150) collate database_default, 
	PARENT_QUEST_CODE VARCHAR(5) collate database_default, 
	QUESTION_TYPE VARCHAR(2) collate database_default, 
	PARENT_ANS_CODE VARCHAR(5) collate database_default, 
	DISPLAY_ORDER NUMERIC(6,0), 
	HierarchicalPath VARCHAR(1000) collate database_default, 
	Level INT
)
-- provides a hierarchical path column than can be used for sorting the questions into the correct order
INSERT INTO #QuestionnaireHierarchies
SELECT * FROM dbo.fnSaludMigration_GetQuestionnaireHierarchies()

CREATE TABLE #QuestionnairesToMigrate
(
	PatientId varchar(25) collate database_default,
	HOSPITAL_NO varchar(10) collate database_default,
	QUEST_HEADER_ID int,
	INSERTED_BY varchar(10) collate database_default,
	INSERTED_DATE datetime,
	AUTHORISED_BY varchar(10) collate database_default,
	AUTHORISED_DATE datetime,
	QUERY_GROUP varchar(4) collate database_default,
	GroupDescription varchar(50) collate database_default,
	MigrationSource varchar(30) collate database_default
)
-- most recent questionnaire in each query group for the patient
INSERT INTO #QuestionnairesToMigrate
select PatientId,qh.HOSPITAL_NO, qh.QUEST_HEADER_ID, qh.INSERTED_BY, qh.INSERTED_DATE, qh.AUTHORISED_BY, qh.AUTHORISED_DATE, qh.QUERY_GROUP, GroupDescription, qh.HOSPITAL_NO + '-' +  cast(qh.QUEST_HEADER_ID as VARCHAR(4)) + '-' + qh.QUERY_GROUP as MigrationSource
from
	(select d.Recordnum as PatientId, qh.HOSPITAL_NO, qh.QUERY_GROUP, qg.DESCRIPTION as GroupDescription, max(qh.QUEST_HEADER_ID) as LatestQ
	from 
	DHS_PX_SM_QUERIES_HEADER qh
	join DEBTOR4 d on d.code = qh.HOSPITAL_NO 
	join DHS_PX_SM_QUERIES q on qh.HOSPITAL_NO = q.HOSPITAL_NO and qh.QUEST_HEADER_ID = q.QUEST_HEADER_ID and q.DATE_REMOVED is null 
	join DHS_PX_SM_QUERYDEFS qd on q.QUERY_CODE = qd.CODE and qd.QUERY_GROUP = qh.QUERY_GROUP
	join DHS_PX_SM_QUERYGROUPS qg on qg.QUERY_GROUP = qh.QUERY_GROUP
	left join DHS_PX_SM_ANSWERDEFS ad on ad.ANSWER_REF = q.ANSWER_REF 
-- Questionnaire needs at least 1 answer
	where  (q.ANSWER_TEXT is not null or ad.DESCRIPTION is not null or q.NOTES IS NOT NULL)
	and qh.AUTHORISED = -1 
	group by d.recordnum, qh.HOSPITAL_NO, qh.QUERY_GROUP, qg.DESCRIPTION) qm
join DHS_PX_SM_QUERIES_HEADER qh on qh.hospital_no = qm.hospital_no and qh.query_group = qm.query_group  
and qh.QUEST_HEADER_ID = qm.LatestQ and qh.AUTHORISED = -1

CREATE NONCLUSTERED INDEX [QuestionnaireMigration_IX1] ON #QuestionnairesToMigrate
(
	[PatientId],
	[HOSPITAL_NO],
	[QUEST_HEADER_ID],
	[QUERY_GROUP],
	INSERTED_DATE
)
	INCLUDE(INSERTED_BY, AUTHORISED_BY, AUTHORISED_DATE)

GO
		SELECT
		qm.PatientId, 
		qm.HOSPITAL_NO, 
		qm.QUERY_GROUP, 
		qm.QUEST_HEADER_ID,
		(
			 SELECT
				'</p><p>'
					+ REPLICATE('&nbsp',(xqh.Level -1) * 6) -- Padding for hierarchical display
					+ xqh.description + '  :  '  + '<strong>' + 
				case when xqh.QUESTION_TYPE In ('sc','yn','al') then max(Replace(Replace(xad.Description,'<New Answer>',''),'Détails',''))
					 when xqh.QUESTION_TYPE In ('ft','tf', 'dt') then xq.ANSWER_TEXT
					 when xqh.QUESTION_TYPE = 'mc' then STRING_AGG(xad.DESCRIPTION,', ') WITHIN GROUP (ORDER BY xad.DISPLAY_ORDER) 
					 when xqh.QUESTION_TYPE = 'gd' then STRING_AGG(dbo.fnSaludMigration_ConvertAdoXmlToHtml(xq.ANSWER_TEXT),', ') 
					 else '' end
					+ '</strong>' + case when xad.DISPLAY_NOTE =-1 and len(xq.NOTES) > 0 then ' Note: ' + xq.NOTES else '' end 
				  FROM #QuestionnaireHierarchies xqh
					left join #QuestionnairesToMigrate xqm on xqm.QUERY_GROUP = xqh.QUERY_GROUP
					JOIN DHS_PX_SM_QUERIES xq on xq.HOSPITAL_NO = qm.HOSPITAL_NO and xq.QUEST_HEADER_ID = xqm.QUEST_HEADER_ID and xq.DATE_REMOVED is null
						and xq.QUERY_CODE = xqh.CODE

					OUTER APPLY 
						(select TOP 1 ANSWER_REF, Description, DISPLAY_NOTE, DISPLAY_ORDER	
								from DHS_PX_SM_ANSWERDEFS where  ANSWER_REF = xq.ANSWER_REF order by DESCRIPTION desc) xad  
				  WHERE xqm.HOSPITAL_NO = qm.HOSPITAL_NO AND xqm.QUEST_HEADER_ID = qm.QUEST_HEADER_ID and xqm.QUERY_GROUP = qm.QUERY_GROUP 
					and xqh.QUERY_GROUP = qm.QUERY_GROUP 
				  GROUP BY xqh.QUERY_TYPE, xqh.DESCRIPTION, xqh.QUESTION_TYPE, xq.ANSWER_TEXT, xad.DISPLAY_NOTE, xq.NOTES, xqh.HierarchicalPath, xqh.Level
				  ORDER BY xqh.QUERY_TYPE, xqh.HierarchicalPath
						FOR XML PATH, TYPE).value(N'.[1]', N'nvarchar(max)') 
				  AS ClinicalText
	into #StagedQuestionnaires
	from #QuestionnaireHierarchies h 
	join #QuestionnairesToMigrate qm on qm.QUERY_GROUP = h.QUERY_GROUP
	left join DHS_PX_SM_QUERIES q on q.HOSPITAL_NO = qm.HOSPITAL_NO and q.QUEST_HEADER_ID = qm.QUEST_HEADER_ID and q.DATE_REMOVED is null
		and q.QUERY_CODE = h.CODE
--	join #QuestionnaireHierarchies qh on qh.QUERY_GROUP = qm.QUERY_GROUP and q.QUERY_CODE = qh.CODE
	join DHS_PX_SM_ANSWERDEFS ad on ad.ANSWER_REF = q.ANSWER_REF 
	group by qm.PatientId, qm.HOSPITAL_NO, qm.QUERY_GROUP, qm.GroupDescription, qm.QUEST_HEADER_ID, qm.INSERTED_BY, qm.INSERTED_DATE, qm.AUTHORISED_BY, qm.AUTHORISED_DATE

	SELECT NEWID() AS ClinicalTextId, sq1.PatientId, sq1.HOSPITAL_NO, sq1.QUERY_GROUP, sq1.QUEST_HEADER_ID, INSERTED_BY, 
		INSERTED_DATE, AUTHORISED_BY, AUTHORISED_DATE, qm.MigrationSource,
		 '<p> <strong> Questionnaire: ' + qg.DESCRIPTION + '</strong> </p> ' 
		 + '<p> Inserted By: ' + INSERTED_BY + ' on ' + CONVERT(VARCHAR(40), INSERTED_DATE, 103) + ' ' + CONVERT(VARCHAR(40), INSERTED_DATE, 108)  + '</p>'
		 + '<p> Authorised By: ' + AUTHORISED_BY + ' on ' + CONVERT(VARCHAR(40), AUTHORISED_DATE, 103) + ' ' + CONVERT(VARCHAR(40), AUTHORISED_DATE, 108)  + '</p>' as HeaderText,
		( SELECT (
			SELECT '</p><p>' + ClinicalText 
	FROM #StagedQuestionnaires sq
	WHERE sq.HOSPITAL_NO = sq1.HOSPITAL_NO and sq.QUEST_HEADER_ID = sq1.QUEST_HEADER_ID and sq.QUERY_GROUP = sq1.QUERY_GROUP and sq.PatientId = sq1.PatientId
	GROUP BY sq.HOSPITAL_NO,sq.PatientId, sq.QUEST_HEADER_ID, sq.QUERY_GROUP, sq.ClinicalText
	FOR XML PATH, TYPE).value(N'.[1]', N'nvarchar(max)') As ClinicalText ) cct
	into #FinalQuestionnaires
	from #StagedQuestionnaires sq1 
	JOIN #QuestionnairesToMigrate qm on sq1.HOSPITAL_NO = qm.HOSPITAL_NO and sq1.PatientId = qm.PatientId and sq1.QUEST_HEADER_ID = qm.QUEST_HEADER_ID and sq1.QUERY_GROUP = qm.QUERY_GROUP
	JOIN DHS_PX_SM_QUERYGROUPS qg ON qm.QUERY_GROUP = qg.QUERY_GROUP
	GROUP BY sq1.PatientId, sq1.HOSPITAL_NO, sq1.QUERY_GROUP, qg.DESCRIPTION, sq1.QUEST_HEADER_ID, INSERTED_BY, INSERTED_DATE, AUTHORISED_BY, AUTHORISED_DATE, MigrationSource

INSERT INTO dbo.PatientClinicalNoteText ([Id], [CreatedDate], [ClinicalNoteText])
	SELECT 
		fq.ClinicalTextId, CAST(fq.INSERTED_DATE as DATETIMEOFFSET), '<p>' + fq.HeaderText + '</p>'  + fq.cct 
	FROM 
	#FinalQuestionnaires fq

INSERT INTO dbo.PatientClinicalNote([CreatedDate], [PatientId], [Status], [PatientClinicalNoteTextId], [DateEntered], [ProviderId], [ClinicId], [Attached], [AuthStatus], MigrationSource2Id)
		SELECT 
			CAST(fq.INSERTED_DATE as DATETIMEOFFSET), fq.PatientId, 1, fq.ClinicalTextId, CAST(fq.INSERTED_DATE as DATETIMEOFFSET),INSERTED_BY,'UDH', 
			0,0, MigrationSource
		FROM
		#FinalQuestionnaires fq

DROP TABLE #QuestionnairesToMigrate
DROP TABLE #QuestionnaireHierarchies
DROP TABLE #StagedQuestionnaires
DROP TABLE #FinalQuestionnaires

