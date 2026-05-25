CREATE OR ALTER FUNCTION dbo.fnSaludMigration_GetQuestionnaireHierarchies()
RETURNS TABLE
AS
RETURN
WITH HierarchyCTE (QUERY_GROUP, QUERY_TYPE, CODE, DESCRIPTION, PARENT_QUEST_CODE, QUESTION_TYPE, PARENT_ANS_CODE, DISPLAY_ORDER, HierarchicalPath, Level)
AS
(
    -- Anchor member: Selects the top-level question (root)
    SELECT 
		qd.QUERY_GROUP,
		qd.QUERY_TYPE,
		qd.CODE,
        qd.DESCRIPTION, 
        qd.PARENT_QUEST_CODE, 
		qd.QUESTION_TYPE,
        qd.PARENT_ANS_CODE, 
		qd.DISPLAY_ORDER,
		CAST('/'  + COALESCE(PARENT_QUEST_CODE,'') 
			+ right('000000' + cast(DISPLAY_ORDER as varchar(6)),6) as VARCHAR(1000)),
        1 AS Level
    FROM 
        DHS_PX_SM_QUERYDEFS qd
    WHERE 
		PARENT_QUEST_CODE IS NULL
--		AND qd.IS_ACTIVE = -1

	   UNION ALL

    -- Recursive member: Joins the table to the CTE to find children
    SELECT 
		qd.QUERY_GROUP,
		qd.QUERY_TYPE,
		qd.CODE,
        qd.DESCRIPTION, 
        qd.PARENT_QUEST_CODE, 
		qd.QUESTION_TYPE,
        qd.PARENT_ANS_CODE, 
		qd.DISPLAY_ORDER,
		CAST(h.HierarchicalPath + '/' +  COALESCE(qd.PARENT_QUEST_CODE,'') + 
			right('000000' + cast(qd.DISPLAY_ORDER as varchar(6)),6) as VARCHAR(1000)),
        h.Level + 1

    FROM 
        DHS_PX_SM_QUERYDEFS qd
		INNER JOIN HierarchyCTE h ON qd.PARENT_QUEST_CODE = h.CODE
--    WHERE qd.IS_ACTIVE = -1 
)
SELECT * FROM HierarchyCTE

GO
