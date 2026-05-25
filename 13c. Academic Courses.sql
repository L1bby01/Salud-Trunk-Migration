-- Academic Courses

/*
   AcademicCourseLevel                                          AcademicCourseEnrolmentYear
 [AcademicCourseId] [Id]   [AcademicCourseLevelId] [AcademicCourseEnrolmentId] [AcademicCourseYearId] [AcademicCourseEnrolmentStatusId]
         |           ^                |                         |                        |                           |
         |           |                |                         |                        |                           |
         |           ------------------                         v                        v                           v
         |                                           AcademicCourseEnrolment        AcademicYear        AcademicCourseEnrolmentStatus
         |                                           [Id] [AcademicCourseId]            [Id]                        [Id]
         |                                                      |
         |                                                      v
         |                                                AcademicCourse
         |                                                     [Id]
         |                                                      ^
         |                                                      |
         --------------------------------------------------------
*/


IF COL_LENGTH('dbo.AcademicYear', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicYear ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicYear WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicCourseEnrolmentYear', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicCourseEnrolmentYear ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicCourseEnrolmentYear WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicCourseEnrolment', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicCourseEnrolment ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicCourseEnrolment WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicCourseLevel', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicCourseLevel ADD [MigrationSourceId] VARCHAR(20) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicCourseLevel WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicCourse', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicCourse ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicCourse WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AcademicReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AcademicReason ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AcademicReason WHERE [MigrationSourceId] IS NOT NULL
GO


DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)


-- academic courses
INSERT INTO dbo.AcademicCourse ([Id], [CreatedDate], [Deleted], [Description], [ActiveStatus], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, COALESCE([DESCRIPTION] + ' (' + [CODE] + ')',[CODE]), 0, [CODE]
	FROM dbo.DHS_STU_DEGREES


-- academic course levels
INSERT INTO dbo.AcademicCourseLevel ([Id], [CreatedDate], [Deleted], [AcademicCourseId], [Description], [YearLevel], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, tCourse.[Id], ISNULL([COURSE_NAME], '') + ' - ' + [YEAR],
		CAST(SUBSTRING([YEAR], PATINDEX('%[0-9]%', [YEAR]), LEN([YEAR])) AS INT), [DEGREE_CODE] + [CODE]
	FROM dbo.DHS_STU_COURSES AS sCourses
	INNER JOIN dbo.AcademicCourse AS tCourse ON tCourse.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sCourses.[DEGREE_CODE]


-- academic reasons
INSERT INTO dbo.AcademicReason ([Id], [CreatedDate], [Deleted], [Description], [ActiveStatus], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0,
		[DESCRIPTION] + ' (' + CAST([CODE] AS VARCHAR(20)) + ')', (CASE WHEN [IS_ACTIVE] = 0 THEN 2 ELSE 0 END), [CODE]
	FROM dbo.DHS_PAT_ALLOC_STU_REASONS


-- academic course enrolment
INSERT INTO dbo.AcademicCourseEnrolment ([Id], [CreatedDate], [Deleted], [ProviderId], [AcademicCourseId], [CurrentProviderCourse],
		[MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, tProvider.[code], tAcademicCourse.[Id], 1,
		sStaff.[STAFF_CODE]
	FROM dbo.DHS_STAFF AS sStaff
	LEFT JOIN dbo.AcademicCourse AS tAcademicCourse ON tAcademicCourse.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sStaff.[DEGREE]
	INNER JOIN dbo.DENTIST4 AS tProvider ON tProvider.[code] COLLATE DATABASE_DEFAULT = sStaff.[STAFF_CODE]
	WHERE sStaff.[DEGREE] IS NOT NULL
	

-- academic years
INSERT INTO dbo.AcademicYear ([Id], [Deleted], [CreatedDate], [Description], [StartDate], [EndDate], [ActiveStatus], [MigrationSourceId])
	VALUES (NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2015', '2015-1-1', '2015-12-31', 0 /* active */, '2015'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2016', '2016-1-1', '2016-12-31', 0 /* active */, '2016'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2017', '2017-1-1', '2017-12-31', 0 /* active */, '2017'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2018', '2018-1-1', '2018-12-31', 0 /* active */, '2018'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2019', '2019-1-1', '2019-12-31', 0 /* active */, '2019'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2020', '2020-1-1', '2020-12-31', 0 /* active */, '2020'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2021', '2021-1-1', '2021-12-31', 0 /* active */, '2021'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2022', '2022-1-1', '2022-12-31', 0 /* active */, '2022'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2023', '2023-1-1', '2023-12-31', 0 /* active */, '2023'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2024', '2024-1-1', '2024-12-31', 0 /* active */, '2024'),
		(NEWID(), 0, Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), '2025', '2025-1-1', '2025-12-31', 0 /* active */, '2025')

/*
INSERT INTO dbo.AcademicCourseEnrolmentYear ([Id], [CreatedDate], [Deleted], [AcademicCourseLevelId], [AcademicCourseEnrolmentId],
		[AcademicCourseYearId], [MigrationSourceId])
	SELECT NEWID(), Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1), 0, ,,, [STAFF_CODE]
	FROM dbo.DHS_STAFF AS sStaff
	INNER JOIN dbo.AcademicCourse AS tAcademicCourse ON tAcademicCourse.[MigrationSourceId] = sStaff.[DEGREE]
	WHERE sStaff.[DEGREE] IS NOT NULL
*/
