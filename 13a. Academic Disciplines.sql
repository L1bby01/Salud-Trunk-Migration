-- Academic Disciplines


IF COL_LENGTH('dbo.AcademicDiscipline', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicDiscipline ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicDiscipline WHERE [MigrationSourceId] IS NOT NULL
GO


-- academic discipline
INSERT INTO dbo.AcademicDiscipline ([Description], [MigrationSourceId])
	SELECT sDiscipline.[DESCRIPTION], sDiscipline.[CODE]
	FROM dbo.DHS_STU_DISCIPLINES AS sDiscipline
	LEFT JOIN dbo.AcademicDiscipline AS tAcademicDiscipline ON tAcademicDiscipline.[Description] = sDiscipline.[DESCRIPTION]
	WHERE tAcademicDiscipline.[Description] IS NULL

IF NOT EXISTS (SELECT 1 FROM dbo.AcademicDiscipline WHERE [Description] = 'No Discipline')
	INSERT INTO dbo.AcademicDiscipline ([Description], [MigrationSourceId])
		VALUES ('No Discipline', '')
