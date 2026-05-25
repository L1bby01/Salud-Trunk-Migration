-- Clinical Sessiions
IF COL_LENGTH('dbo.ClinicalSession', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ClinicalSession ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.ClinicalSession WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.BLOCK6', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.BLOCK6 ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.BLOCK6 WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AppointmentRosterProviders', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AppointmentRosterProviders ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AppointmentRosterProviders WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.ClinicalSessionType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ClinicalSessionType ADD [MigrationSourceId] VARCHAR(3) DEFAULT NULL END
GO
DELETE FROM dbo.ClinicalSessionType WHERE [MigrationSourceId] IS NOT NULL
GO

-- temporary fix for bad Montreal data
UPDATE dbo.DHS_CLINICS SET [CLINIC_DATE] = '2026-07-15 00:00:00.000' WHERE [CLINIC_DATE] = '5026-07-15 00:00:00.000'
GO

-- clinical session types
INSERT INTO dbo.ClinicalSessionType ([StartTime], [EndTime], [Description], [MigrationSourceId])
	SELECT CAST(sClinicSessions.[START_TIME] AS TIME), CAST(sClinicSessions.[STOP_TIME] AS TIME),
		sClinicSessions.[CODE], sClinicSessions.[CODE]
	FROM dbo.DHS_CLINIC_SESSIONS AS sClinicSessions
	LEFT JOIN dbo.ClinicalSessionType AS tClinicalSessionType ON tClinicalSessionType.[Description] = sClinicSessions.[DESCRIPTION]
	WHERE tClinicalSessionType.[Description] IS NULL


DECLARE @supervisorRoleId AS UNIQUEIDENTIFIER = (SELECT MIN([Id])
	FROM dbo.AcademicRole
	WHERE [SupervisorRole] = 1)

DECLARE @migrationProviderRoleId AS UNIQUEIDENTIFIER = (SELECT TOP 1 [DefaultAcademicRoleId] FROM dbo.DENTIST4 WHERE [Code] = 'MIGRATION' AND [Deleted] = 0)


INSERT INTO dbo.ClinicalSession ([SessionTypeId], [Status], [Location], [Notes], [Supervisor], [AppointmentSlotSize],
		[MigrationSourceId])
	SELECT 
		tClinicalSessionType.[Id],
		CASE
			WHEN sClinic.[STATUS] = 'O' THEN 1 /* eClinicalSessionStatus.Open */
			WHEN sClinic.[STATUS] = 'R' THEN 2 /* eClinicalSessionStatus.Restricted */
			WHEN sClinic.[STATUS] = 'C' THEN 4 /* eClinicalSessionStatus.Cancelled */
			ELSE 3 /* eClinicalSessionStatus.Complete */
		END,
		sClinic.[LOCATION],
		case when len(sClinic.[NOTES]) > 0 THEN sClinic.[NOTES] end,
		CASE WHEN sClinic.[LEAD_OPERATOR] IS NULL OR sClinic.[LEAD_OPERATOR] = '' THEN 0 /* eRequireSupervisor.NotRequired */ ELSE 1 /* eRequireSupervisor.RequiredCanEditInAppointment */ END,
		sClinic.[SLOT_LENGTH],
		sClinic.[CLINIC_CODE]
	FROM dbo.DHS_CLINICS AS sClinic
	INNER JOIN dbo.ClinicalSessionType AS tClinicalSessionType ON tClinicalSessionType.[Description] COLLATE DATABASE_DEFAULT = sClinic.[CLINIC_SESSION]
	

DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID()
DECLARE @siteIdText AS VARCHAR(5) = CAST(@siteId AS VARCHAR(5))
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @zoneId AS INT = (SELECT [Id] FROM Tzdb.Zones WHERE [Name] = @timezone)

DECLARE @nextBlockRecordNumber AS INT = 0
EXECUTE dbo.spSaludMigration_GetNextRecordNumIdOnly 'BLOCK6', @nextBlockRecordNumber OUTPUT

;With ClinicAttendants as
(
select cs.Id, ca.STAFF_CODE, ar.[Id] AS RoleId, ar.[AppointmentsAllowedDefault], ar.[SupervisorRole]
FROM dbo.ClinicalSession AS cs
	INNER JOIN dbo.DHS_CLINICS AS c ON cs.[MigrationSourceId] COLLATE DATABASE_DEFAULT = c.[CLINIC_CODE]
	INNER JOIN dbo.DHS_CLINIC_ATTENDANTS AS ca ON c.[CLINIC_CODE] = ca.[CLINIC_CODE]
	INNER JOIN dbo.DHS_STAFF s ON ca.STAFF_CODE = s.STAFF_CODE
	INNER JOIN dbo.DHS_STAFF_CLINIC_ROLES AS cr ON COALESCE(ca.CAPACITY, ca.[OPERATOR_DEFAULT_ROLE]) = cr.[ROLE]
	INNER JOIN dbo.AcademicRole AS ar ON ar.[Description] COLLATE DATABASE_DEFAULT = cr.[DESCRIPTION]
),
LeadOperators as
(
select cs.iD, c.LEAD_OPERATOR, ar.[Id] AS RoleId, ar.[AppointmentsAllowedDefault], ar.[SupervisorRole]
from dbo.ClinicalSession AS cs
	INNER JOIN dbo.DHS_CLINICS AS c ON cs.[MigrationSourceId] COLLATE DATABASE_DEFAULT = c.[CLINIC_CODE]
	INNER JOIN dbo.DHS_STAFF s on c.LEAD_OPERATOR = s.STAFF_CODE
	INNER JOIN AcademicRole ar on ar.Id = @supervisorRoleId
)
select coalesce(lo.Id, ca.Id) as ClinicalSessionId, coalesce(lo.LEAD_OPERATOR, ca.STAFF_CODE) as ProviderId, coalesce(lo.RoleId, ca.RoleId) as RoleId,
coalesce(lo.[AppointmentsAllowedDefault], ca.[AppointmentsAllowedDefault]) as [AppointmentsAllowedDefault], coalesce(lo.[SupervisorRole], ca.[SupervisorRole]) as [SupervisorRole]
into #AllAttendants
from ClinicAttendants ca
full outer join LeadOperators lo on ca.Id = lo.Id and ca.STAFF_CODE = lo.LEAD_OPERATOR

DECLARE @disciplineNoneId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.AcademicDiscipline WHERE [Description] = 'No Discipline')

INSERT INTO dbo.BLOCK6 ([RecordNum], [SiteID], [CreatedDate], [CreatedTime], [providerCode], [wType], [BlockDateTime],
		[wLength], [reason], [lClinicColour], [RoleId], [DisciplineId], [AppointmentsAllowed], [DefaultOtherProvider],
		[Notes], [Clinic], [ClinicalSessionId], [MigrationSourceId])
	SELECT REPLICATE('0', 10 - LEN(CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextBlockRecordNumber AS VARCHAR(10))))
			+ CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextBlockRecordNumber AS VARCHAR(10)) + ':00121:'
			+ REPLICATE('0', 5 - LEN(@siteIdText)) + @siteIdText AS [Recordnum],
		@siteId, GETDATE(), GETDATE(), COALESCE(v.ProviderId,'MIGRATION'), 3 /* eBRSType.Roster */,
		TODATETIMEOFFSET(CAST(sClinic.[CLINIC_DATE] AS DATETIME) + CONVERT(DATETIME, '1900-01-01 ' + ISNULL(sClinic.[START_TIME], '')),
			CONCAT(CASE WHEN tIntervals.[OffsetMinutes] < 0 THEN '-' ELSE '+' END,
			CASE WHEN ABS(tIntervals.[OffsetMinutes]) < 600 THEN '0' ELSE '' END, ABS(tIntervals.[OffsetMinutes]) / 60, ':00')),
		DATEDIFF(MINUTE, CAST('1900-01-01 ' + sClinic.[START_TIME] + ':00' AS DATETIME), CAST('1900-01-01 ' + sClinic.[STOP_TIME] + ':00' AS DATETIME)),
		sLocation.[SHORT_DESC] + ' ' + sDiscipline.[DESCRIPTION],
		8454143 /* 0x80FFFF */,
		COALESCE(v.RoleId,@migrationProviderRoleId),
		COALESCE(tDiscipline.[Id], @disciplineNoneId),
		1,
		0,
		case when len(sClinic.[NOTES]) > 0 then sClinic.[NOTES] end,
		sClinic.[LOCATION],
		tClinicalSession.[Id],
		sClinic.[CLINIC_CODE]
	FROM dbo.DHS_CLINICS AS sClinic
	LEFT JOIN Tzdb.Intervals AS tIntervals ON tIntervals.[ZoneId] = @zoneId AND sClinic.[CLINIC_DATE] BETWEEN tIntervals.[LocalStart] AND tIntervals.[LocalEnd]
	INNER JOIN dbo.DHS_LOCATIONS AS sLocation ON sLocation.[LOCATION_CODE] = sClinic.[LOCATION]
	LEFT JOIN dbo.DHS_STU_DISCIPLINES AS sDiscipline ON sDiscipline.[CODE] = sClinic.[DISCIPLINE_CODE]
	LEFT JOIN dbo.AcademicDiscipline AS tDiscipline ON tDiscipline.[Description] COLLATE DATABASE_DEFAULT = sDiscipline.[DESCRIPTION]
	LEFT JOIN dbo.DENTIST4 AS tProvider ON tProvider.[code] COLLATE DATABASE_DEFAULT = sClinic.[LEAD_OPERATOR]
	INNER JOIN dbo.ClinicalSession AS tClinicalSession ON tClinicalSession.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sClinic.[CLINIC_CODE]
	OUTER APPLY
		(SELECT TOP 1 [ProviderId], [RoleId]
			FROM #AllAttendants 
			WHERE [ClinicalSessionId] = tClinicalSession.[Id]
			ORDER BY [SupervisorRole], [ProviderId]) v

-- all appointments should be in clinical sessions
UPDATE tAppointment
	SET tAppointment.[ClinicalSessionId] = tRoster.[RecordNum]
	FROM dbo.APPT6 AS tAppointment
	INNER JOIN dbo.DHS_APPOINTMENTS AS sAppointment ON sAppointment.[APPT_NUMBER] = tAppointment.[MigrationSourceId] COLLATE DATABASE_DEFAULT
	INNER JOIN dbo.ClinicalSession AS tClinicalSession ON tClinicalSession.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sAppointment.[CLINIC_CODE]
	INNER JOIN dbo.BLOCK6 AS tRoster ON tRoster.[ClinicalSessionId]= tClinicalSession.[Id]

INSERT INTO dbo.AppointmentRosterProviders ([RosterId], [Order], [ProviderId], [RoleId], [AppointmentsAllowed],
		[DefaultOtherProvider], [MigrationSourceId])
	SELECT tBlock.[RecordNum], 1, clinicalAttendants.[ProviderId], clinicalAttendants.[RoleId],
		tBlock.[AppointmentsAllowed], tBlock.[DefaultOtherProvider], tSession.[MigrationSourceId]
	FROM #AllAttendants AS clinicalAttendants
	INNER JOIN dbo.BLOCK6 AS tBlock ON clinicalAttendants.[ClinicalSessionId] = tBlock.[ClinicalSessionId]
	INNER JOIN dbo.ClinicalSession AS tSession ON tBlock.[ClinicalSessionId] = tSession.[Id]
	INNER JOIN dbo.DHS_CLINICS AS sClinic ON sClinic.[CLINIC_CODE] = tSession.[MigrationSourceId] COLLATE DATABASE_DEFAULT
	INNER JOIN dbo.DENTIST4 AS tProvider ON clinicalAttendants.[ProviderId] = tProvider.[code] COLLATE DATABASE_DEFAULT
	WHERE clinicalAttendants.[ProviderId] <> tBlock.[providerCode] COLLATE DATABASE_DEFAULT
	ORDER BY tBlock.[RecordNum], [ProviderId]

-- the order field of the appointment roster provider records created above can have gaps in the order, and also can have
-- providers that share the same order number. Re-order the providers within the clinical session so that:
-- i. the order numbers start from one.
-- ii. the existing ordering is preserved
-- iii. there are no gaps
;WITH ReOrderedProviders AS (
    SELECT [RosterId], arp.[Id], ROW_NUMBER() OVER (PARTITION BY [RosterId] ORDER BY ar.[SupervisorRole] DESC, [Order]) AS [NewOrder]
    FROM dbo.AppointmentRosterProviders AS arp
	INNER JOIN dbo.AcademicRole AS ar ON [RoleId] = ar.[Id]
)
UPDATE tAppointmentRosterProviders
	SET tAppointmentRosterProviders.[Order] = r.[NewOrder]
	FROM dbo.AppointmentRosterProviders AS tAppointmentRosterProviders
	INNER JOIN ReOrderedProviders AS r ON tAppointmentRosterProviders.[Id] = r.[Id]

DROP TABLE #AllAttendants
