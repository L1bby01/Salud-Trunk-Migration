-- Appointments


-- disable all the indexes (except the clustered index) on the appointment table
EXECUTE dbo.spSaludMigration_AlterTableNonClusteredIndex 'APPT6', 'DISABLE'
GO

IF COL_LENGTH('dbo.APPT6', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.APPT6 ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.APPT6 WHERE MigrationSourceId IS NOT NULL
GO

IF COL_LENGTH('dbo.AppointmentEvent', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AppointmentEvent ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.AppointmentEvent WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.EpisodeLink', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.EpisodeLink ADD [MigrationSourceId] VARCHAR(36) DEFAULT NULL END
GO
DELETE FROM dbo.EpisodeLink WHERE [EntityType] = 3 /* eEntityType.Appointment */
GO

IF COL_LENGTH('dbo.SessionType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.SessionType ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.SessionType
GO

IF COL_LENGTH('dbo.AppointmentCancellationReason', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AppointmentCancellationReason ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.AppointmentCancellationReason WHERE [MigrationSourceId] IS NOT NULL
GO


-- appointments that have the same provider code for operator 1 and operator 2, differing only
-- by case - treat them as if there was no operator 2
UPDATE dbo.DHS_APPOINTMENTS SET [OPERATOR2_TO_SEE] = NULL, [OPERATOR2_ROLE] = NULL, [OPERATOR2_SEEN] = NULL
	WHERE [OPERATOR1_TO_SEE] = [OPERATOR1_SEEN]
		AND [OPERATOR2_TO_SEE] = [OPERATOR2_SEEN]
		AND [OPERATOR1_TO_SEE] = [OPERATOR2_TO_SEE]


-- session types
INSERT INTO dbo.SessionType ([SessionTypeDescription], [SessionTypeColour], [ActiveStatus],
		[MigrationSourceId])
	SELECT [DESCRIPTION], '#8F8F8F' /* grey */, 0 /* active */, [TYPE]
	FROM dbo.DHS_APPOINTMENT_TYPES


-- cancellation reasons
INSERT INTO dbo.AppointmentCancellationReason ([CancellationReasonDescription], [ExtractCode], [CancellationType],
		[RequireReason], [CanUseInPortal], [IsNotCountInCancellationStatistics], [DidNotWait], [ActiveStatus],
		[MigrationSourceId])
	SELECT RTRIM([DESCRIPTION]) + CASE
            WHEN COUNT(*) OVER (PARTITION BY [DESCRIPTION]) > 1 THEN
                CASE WHEN [STATUS_GROUP] = 'C' THEN ' (Clinic)'
                     WHEN [STATUS_GROUP] = 'P' THEN ' (Patient)'
                     ELSE ''
                END
            ELSE ''
			END, [CODE],
		CASE WHEN [STATUS_GROUP] = 'C' THEN 1 /* eCancellationType.ByClinic */ ELSE 0 /* eCancellationType.ByPatient */ END,
		0, 0, 0, 0, 0 /* active */, [CODE]
	FROM dbo.DHS_APPT_STATUS_DETAILS


-- appointments

-- optimise performance by avoiding repeated casts and calculations
DECLARE @siteId AS NUMERIC(10,0) = dbo.fnSpark_GetSiteID()
DECLARE @siteIdText AS VARCHAR(5) = CAST(@siteId AS VARCHAR(5))
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @zoneId AS INT = (SELECT [Id] FROM Tzdb.Zones WHERE [Name] = @timezone)
DECLARE @blankGuid AS UNIQUEIDENTIFIER = CAST(CAST(0 AS BINARY) AS UNIQUEIDENTIFIER)

UPDATE dbo.FILEINFO SET [NextRecordNum] = 0 WHERE [FileName] = 'APPT6' AND [lSiteID] = @siteId
DECLARE @nextAppointmentRecordNumber AS INT = 0

UPDATE dbo.UID SET [lLastNumUsed] = 999
	WHERE [Deleted] = 0 AND [wKey] = 59 /* appointment */ AND [SiteId] = @siteId
DECLARE @nextAppointmentUIDNumber AS INT = 999


INSERT INTO dbo.APPT6 ([RecordNum], [SiteID], [CreatedDate], [CreatedTime], [UpdatedDate], [UpdatedTime],
		[AppointmentCreatedDateTime], [ridPatient], [uLength], [lastUserEdit], [dentist], [room], [wStatus], [apptCat],
		[cancelReason], [clinicCode],  [uidApptID], [cancellationNotes], [Date], [Notes], [CompletedDateTime],
		[CancellationDateTime], [SeenTime], [LinkedApptId], [LinkedApptPrimary], [LinkedItemId], [bNewPatient],
		[ChairLocation], [MigrationSourceId])
	SELECT REPLICATE('0', 10 - LEN(CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextAppointmentRecordNumber AS VARCHAR(10))))
			+ CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextAppointmentRecordNumber AS VARCHAR(10)) + ':00120:'
			+ REPLICATE('0', 5 - LEN(@siteIdText)) + @siteIdText AS [Recordnum],
		@siteId, sAppointment.[DATE_CREATED], sAppointment.[DATE_CREATED], sAppointment.[UPDATED_DATE],
		sAppointment.[UPDATED_DATE],
		CASE WHEN sAppointment.[DATE_CREATED] = '1900-01-01 00:00:00.000'
			THEN Tzdb.ConvertZone(sAppointment.[UPDATED_DATE], @timezone, @timezone, 1, 1)
			ELSE Tzdb.ConvertZone(sAppointment.[DATE_CREATED], @timezone, @timezone, 1, 1) END,
		tPatient.[RecordNum], sAppointment.[DURATION_TO_SEE], sAppointment.[UPDATED_BY], sAppointment.[OPERATOR1_TO_SEE],
		ar.RoomName,
		CASE WHEN sAppointment.[STATUS] IN ('A', 'L') THEN 3 /* eAppointmentState.Complete  */
			WHEN sAppointment.[STATUS] IN ('B', 'D') THEN 1 /* eAppointmentState.Booked */
			WHEN sAppointment.[STATUS] IN ('C', 'P') THEN 7 /* eAppointmentState.Cancelled */
			WHEN sAppointment.[STATUS] = 'R' THEN 8 /* eAppointmentState.Deleted */
			WHEN sAppointment.[STATUS] = 'W' THEN 2 /* eAppointmentState.Arrived */
			ELSE 1 /* eAppointmentState.Booked */ END,
		COALESCE(sAppointmentType.[DESCRIPTION], ''),
		CASE WHEN sAppointment.[STATUS] IN ('C', 'P') THEN tCancelReason.[CancellationReasonDescription] END,
		COALESCE(sClinic.[LOCATION], 'UDH'),
		REPLICATE('0', 10 - LEN(CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextAppointmentUIDNumber AS VARCHAR(10))))
			+ CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) + @nextAppointmentUIDNumber AS VARCHAR(10)) + ':01059:'
			+ REPLICATE('0', 5 - LEN(@siteIdText)) + @siteIdText AS [Recordnum],
		CASE WHEN sAppointment.[STATUS] IN ('C', 'P') THEN sAppointment.[CANC_SYSTEM_NOTE] END,
		TODATETIMEOFFSET(CAST(sClinic.[CLINIC_DATE] AS DATETIME) + CONVERT(DATETIME, '1900-01-01 ' + ISNULL(sAppointment.[TIME_START_TO_SEE], '')),
			CONCAT(CASE WHEN tIntervals.[OffsetMinutes] < 0 THEN '-' ELSE '+' END,
			CASE WHEN ABS(tIntervals.[OffsetMinutes]) < 600 THEN '0' ELSE '' END, ABS(tIntervals.[OffsetMinutes]) / 60, ':00')),
		sAppointment.[NOTES], NULL /* complete date/time set below */, NULL /* cancellation date/time set below */,
		CASE WHEN sAppointment.[TIME_START_SEEN] IS NULL THEN NULL ELSE
		TODATETIMEOFFSET(CAST(sClinic.[CLINIC_DATE] AS DATETIME) + CONVERT(DATETIME, '1900-01-01 ' + ISNULL(sAppointment.[TIME_START_SEEN], '')),
			CONCAT(CASE WHEN tIntervals.[OffsetMinutes] < 0 THEN '-' ELSE '+' END,
				CASE WHEN ABS(tIntervals.[OffsetMinutes]) < 600 THEN '0' ELSE '' END, ABS(tIntervals.[OffsetMinutes]) / 60, ':00'))
			END,
		@blankGuid, 1, @blankGuid, 0, sClinic.[LOCATION], sAppointment.[APPT_NUMBER]
	FROM dbo.DHS_APPOINTMENTS AS sAppointment
	LEFT JOIN dbo.DHS_APPOINTMENT_TYPES AS sAppointmentType ON sAppointmentType.[TYPE] = sAppointment.[TYPE]
	LEFT JOIN dbo.AppointmentCancellationReason AS tCancelReason ON tCancelReason.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sAppointment.[STATUS_DETAILS]
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sAppointment.[HOSPITAL_NO]
	INNER JOIN dbo.DHS_CLINICS AS sClinic ON sAppointment.[CLINIC_CODE] = sClinic.[CLINIC_CODE]
	LEFT JOIN dbo.AppointmentRoom ar on ar.RoomName = sAppointment.CHAIRNO
	LEFT JOIN Tzdb.Intervals AS tIntervals ON tIntervals.[ZoneId] = @zoneId AND sClinic.[CLINIC_DATE] BETWEEN tIntervals.[LocalStart] AND tIntervals.[LocalEnd]
	WHERE sAppointment.[STATUS] IN ('A', 'L', 'B', 'D', 'C', 'P', 'W') -- Booked, Completed, Cancelled, or Arrived
		AND sAppointment.[HOSPITAL_NO] IS NOT NULL
		AND sAppointment.[OPERATOR1_TO_SEE] IS NOT NULL
		AND tPatient.[Deleted] = 0

-- set appointment completed date/time
UPDATE tAppointment 
	SET tAppointment.[CompletedDateTime] = TODATETIMEOFFSET(CAST(sClinic.[CLINIC_DATE] AS DATETIME) + CONVERT(DATETIME, '1900-01-01 ' + COALESCE(sAppointment.[TIME_STOP_SEEN],sAppointment.[TIME_STOP_TO_SEE], '')),
		CONCAT(CASE WHEN tIntervals.[OffsetMinutes] < 0 THEN '-' ELSE '+' END,
		CASE WHEN ABS(tIntervals.[OffsetMinutes]) < 600 THEN '0' ELSE '' END, ABS(tIntervals.[OffsetMinutes]) / 60, ':00'))
	FROM dbo.APPT6 AS tAppointment
	INNER JOIN dbo.DHS_APPOINTMENTS AS sAppointment ON sAppointment.[APPT_NUMBER] = tAppointment.[MigrationSourceId] COLLATE DATABASE_DEFAULT
	INNER JOIN dbo.DHS_CLINICS AS sClinic ON sAppointment.[CLINIC_CODE] = sClinic.[CLINIC_CODE]
	LEFT JOIN Tzdb.Intervals AS tIntervals ON tIntervals.[ZoneId] = @zoneId AND sClinic.[CLINIC_DATE] BETWEEN tIntervals.[LocalStart] AND tIntervals.[LocalEnd]
	WHERE [wStatus] = 3 /* completed */ AND [MigrationSourceId] IS NOT NULL

-- set appointment cancellation date/time
UPDATE tAppointment 
	SET tAppointment.[CancellationDateTime] = TODATETIMEOFFSET(CAST(sClinic.[CLINIC_DATE] AS DATETIME) + CONVERT(DATETIME, '1900-01-01 ' + ISNULL(sAppointment.[TIME_START_TO_SEE], '')),
		CONCAT(CASE WHEN tIntervals.[OffsetMinutes] < 0 THEN '-' ELSE '+' END,
		CASE WHEN ABS(tIntervals.[OffsetMinutes]) < 600 THEN '0' ELSE '' END, ABS(tIntervals.[OffsetMinutes]) / 60, ':00'))
	FROM dbo.APPT6 AS tAppointment
	INNER JOIN dbo.DHS_APPOINTMENTS AS sAppointment ON sAppointment.[APPT_NUMBER] = tAppointment.[MigrationSourceId] COLLATE DATABASE_DEFAULT 
	INNER JOIN dbo.DHS_CLINICS AS sClinic ON sAppointment.[CLINIC_CODE] = sClinic.[CLINIC_CODE]
	LEFT JOIN Tzdb.Intervals AS tIntervals ON tIntervals.[ZoneId] = @zoneId AND sClinic.[CLINIC_DATE] BETWEEN tIntervals.[LocalStart] AND tIntervals.[LocalEnd]
	WHERE [wStatus] = 7 /* cancelled */ AND [MigrationSourceId] IS NOT NULL

-- appointment events
insert into AppointmentEvent (EventType, AppointmentId, PatientId, EventBy, EventDate, MigrationSourceId)
select 
	1 /*Booked*/, 
	a6.uidApptID,
	a6.ridPatient,
	CREATED_BY,
	Tzdb.ConvertZone(DATE_CREATED, @timezone, @timezone, 1, 1),
	APPT_NUMBER COLLATE DATABASE_DEFAULT 
from dbo.DHS_APPOINTMENTS a
join APPT6 a6 on a6.MigrationSourceId COLLATE DATABASE_DEFAULT = a.APPT_NUMBER
where DATE_CREATED is not null and CREATED_BY is not null
union all
	select 
		7 /*Confirmed*/, 
		a6.uidApptID,
		a6.ridPatient,
		'MIGRATION',
		Tzdb.ConvertZone(DATE_CONFIRMED, @timezone, @timezone, 1, 1),
		APPT_NUMBER 
	from dbo.DHS_APPOINTMENTS a
	join APPT6 a6 on a6.MigrationSourceId COLLATE DATABASE_DEFAULT = a.APPT_NUMBER
	where DATE_CONFIRMED is not null 
union all
	select 
		5 /*Seen*/,
		a6.uidApptID,
		a6.ridPatient,
		a6.dentist COLLATE DATABASE_DEFAULT,
		SeenTime,
		a6.MigrationSourceId
	from appt6 a6
	where SeenTime is not null
union all
	select 
		6 /*Completed*/,
		a6.uidApptID,
		a6.ridPatient,
		a6.dentist COLLATE DATABASE_DEFAULT,
		CompletedDateTime,
		a6.MigrationSourceId
	from appt6 a6
where CompletedDateTime is not null


-- episode links
INSERT INTO dbo.EpisodeLink ([EpisodeId], [EntityId], [EntityGuid], [EntityType], [InitiatingLink], [MigrationSourceId])
	SELECT tEpisode.[Id], tAppointment.[uidApptID], NULL, 3 /* eEntityType.Appointment */, 0,
		sAppointments.[EPISODE_NO] + '-' + sAppointments.[APPT_NUMBER]
	FROM dbo.APPT6 AS tAppointment
	INNER JOIN dbo.DHS_APPOINTMENTS sAppointments ON tAppointment.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sAppointments.[APPT_NUMBER]
	INNER JOIN dbo.Episode AS tEpisode ON sAppointments.[EPISODE_NO] = LEFT(tEpisode.[EpisodeNumber], 10) COLLATE DATABASE_DEFAULT


DECLARE @count AS INT = (SELECT COUNT(1) FROM dbo.APPT6 WHERE [MigrationSourceId] IS NOT NULL)
UPDATE dbo.FILEINFO SET [NextRecordNum] = @nextAppointmentRecordNumber + @count
	WHERE [FileName] = 'APPT6' AND [lSiteID] = @siteId
UPDATE dbo.UID SET [lLastNumUsed] = @nextAppointmentUIDNumber + @count
	WHERE [Deleted] = 0 AND [wKey] = 59 /* appointments */ AND [SiteId] = @siteId


-- restore the indexes that were previously disabled on the appointment table
EXECUTE dbo.spSaludMigration_AlterTableNonClusteredIndex 'APPT6', 'REBUILD'
GO
