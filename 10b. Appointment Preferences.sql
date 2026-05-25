-- Appointment Preferences


IF COL_LENGTH('dbo.PatientApptPref', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PatientApptPref ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientApptPref WHERE [MigrationSourceId] IS NOT NULL

IF COL_LENGTH('dbo.PatientAdminNoteEvent', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.PatientAdminNoteEvent ADD [MigrationSource3Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientAdminNoteEvent WHERE [MigrationSource3Id] IS NOT NULL

IF COL_LENGTH('dbo.PatientAdminNote', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.PatientAdminNote ADD [MigrationSource3Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientAdminNote WHERE [MigrationSource3Id] IS NOT NULL

IF COL_LENGTH('dbo.TagAssignment', 'MigrationSource4Id') IS NULL BEGIN ALTER TABLE dbo.TagAssignment ADD [MigrationSource4Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.TagAssignment WHERE [MigrationSource4Id] IS NOT NULL


-- appointment preferences for morning and afternoon
INSERT INTO dbo.PatientApptPref ([PatientId], [MondayAM], [MondayPM], [TuesdayAM], [TuesdayPM], [WednesdayAM],
		[WednesdayPM], [ThursdayAM], [ThursdayPM], [FridayAM], [FridayPM], [SaturdayAM], [SaturdayPM],
		[SundayAM], [SundayPM], [MigrationSourceId])
	SELECT tPatient.[RecordNum],
		CASE WHEN sAvailable.[btc_mon_am] = -1 OR sAvailable.[afa_mon_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_mon_pm] = -1 OR sAvailable.[afa_mon_pm] = -1
			OR sAvailable.[btc_mon_eve] = -1 OR sAvailable.[afa_mon_eve] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_tue_am] = -1 OR sAvailable.[afa_tue_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_tue_pm] = -1 OR sAvailable.[afa_tue_pm] = -1
			OR sAvailable.[btc_tue_eve] = -1 OR sAvailable.[afa_tue_eve] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_wed_am] = -1 OR sAvailable.[afa_wed_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_wed_pm] = -1 OR sAvailable.[afa_wed_pm] = -1
			OR sAvailable.[btc_wed_eve] = -1 OR sAvailable.[afa_wed_eve] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_thu_am] = -1 OR sAvailable.[afa_thu_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_thu_pm] = -1 OR sAvailable.[afa_thu_pm] = -1
			OR sAvailable.[btc_thu_eve] = -1 OR sAvailable.[afa_thu_eve] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_fri_am] = -1 OR sAvailable.[afa_fri_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_fri_pm] = -1 OR sAvailable.[afa_fri_pm] = -1
			OR sAvailable.[btc_fri_eve] = -1 OR sAvailable.[afa_fri_eve] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_sat_am] = -1 OR sAvailable.[afa_sat_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_sat_pm] = -1 OR sAvailable.[afa_sat_pm] = -1
			OR sAvailable.[btc_sat_eve] = -1 OR sAvailable.[afa_sat_eve] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_sun_am] = -1 OR sAvailable.[afa_sun_am] = -1 THEN 1 ELSE 0 END,
		CASE WHEN sAvailable.[btc_sun_pm] = -1 OR sAvailable.[afa_sun_pm] = -1
			OR sAvailable.[btc_sun_eve] = -1 OR sAvailable.[afa_sun_eve] = -1 THEN 1 ELSE 0 END,
		sAvailable.[hospital_no]
	FROM dbo.DHS_APPOINT_AVAIL AS sAvailable
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sAvailable.[HOSPITAL_NO]


-- appointment preferences for evenings are sticky notes
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @dateTimeNowOffset AS DATETIMEOFFSET = Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1)

-- get the id of the general tag
IF NOT EXISTS (SELECT [Id] FROM dbo.Tag WHERE [Name] = 'General' AND [Category] = 2 /* eTagType.AdminNote */)
	INSERT INTO dbo.Tag ([Name], [Category]) VALUES (N'General', 2 /* eTagType.AdminNote */)
DECLARE @tagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag WHERE [Name] = 'General' AND [Category] = 2 /* eTagType.AdminNote */)

CREATE TABLE #ApptNotes
(
	[noteId] UNIQUEIDENTIFIER NOT NULL,
	[hospital_no] VARCHAR(10) NOT NULL,
	[debtorRecordNum] VARCHAR(25) NOT NULL,
	[text] NVARCHAR(500) NOT NULL
)

;WITH AppointmentAvailability AS
(
	SELECT
		CASE WHEN [btc_mon_eve] = -1 OR [afa_mon_eve] = -1 THEN 1 ELSE 0 END AS [mondayEvening],
		CASE WHEN [btc_tue_eve] = -1 OR [afa_tue_eve] = -1 THEN 1 ELSE 0 END AS [tuesdayEvening],
		CASE WHEN [btc_wed_eve] = -1 OR [afa_wed_eve] = -1 THEN 1 ELSE 0 END AS [wednesdayEvening],
		CASE WHEN [btc_thu_eve] = -1 OR [afa_thu_eve] = -1 THEN 1 ELSE 0 END AS [thursdayEvening],
		CASE WHEN [btc_fri_eve] = -1 OR [afa_fri_eve] = -1 THEN 1 ELSE 0 END AS [fridayEvening],
		CASE WHEN [btc_sat_eve] = -1 OR [afa_sat_eve] = -1 THEN 1 ELSE 0 END AS [saturdayEvening],
		CASE WHEN [btc_sun_eve] = -1 OR [afa_sun_eve] = -1 THEN 1 ELSE 0 END AS [sundayEvening],
		[hospital_no]
	FROM dbo.DHS_APPOINT_AVAIL
	WHERE EXISTS
	(
		SELECT 1
		FROM (VALUES
			([btc_mon_eve]), ([btc_tue_eve]), ([btc_wed_eve]), ([btc_thu_eve]), ([btc_fri_eve]),
			([btc_sat_eve]), ([btc_sun_eve]), ([afa_mon_eve]), ([afa_tue_eve]), ([afa_wed_eve]),
			([afa_thu_eve]), ([afa_fri_eve]), ([afa_sat_eve]), ([afa_sun_eve])
		) v(x)
		WHERE x = -1
	)
)
INSERT INTO #ApptNotes ([noteId], [hospital_no], [debtorRecordNum], [text])
	SELECT n.[noteId], a.[hospital_no], tPatient.[RecordNum], t.[text]
	FROM AppointmentAvailability AS a
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] = a.[hospital_no] AND tPatient.[Deleted] = 0
	CROSS APPLY (SELECT NEWID() AS [noteId]) AS n
	CROSS APPLY
	(
		SELECT
			N'<p>The patient has indicated availability on the following evenings:</p>'
				+ CASE WHEN a.[mondayEvening] <> 0 THEN N'<p>Monday evening</p>' ELSE N'' END
				+ CASE WHEN a.[tuesdayEvening] <> 0 THEN N'<p>Tuesday evening</p>' ELSE N'' END
				+ CASE WHEN a.[wednesdayEvening] <> 0 THEN N'<p>Wednesday evening</p>' ELSE N'' END
				+ CASE WHEN a.[thursdayEvening] <> 0 THEN N'<p>Thursday evening</p>' ELSE N'' END
				+ CASE WHEN a.[fridayEvening] <> 0 THEN N'<p>Friday evening</p>' ELSE N'' END
				+ CASE WHEN a.[saturdayEvening] <> 0 THEN N'<p>Saturday evening</p>' ELSE N'' END
				+ CASE WHEN a.[sundayEvening] <> 0 THEN N'<p>Sunday evening</p>' ELSE N'' END
			AS [text]
	) AS t

INSERT INTO dbo.PatientAdminNote ([Id], [CreatedDate], [PatientId], [Note], [Header], [Sticky],
		[ShowStickyWhenMakingAppointment], [Clinic], [Status], [UserId], [MigrationSource3Id])
	SELECT [noteId], @dateTimeNowOffset, [debtorRecordNum], [text], N'Evening Appointment Availability',
		1, 1, 'UDH', 1 /* ePatientAdminNoteStatus.Active */, 'MIGRATION', [hospital_no]
	FROM #ApptNotes

INSERT INTO dbo.PatientAdminNoteEvent ([CreatedDate], [EventBy], [PatientAdminNoteId], [EventType],
		[EventDetails], [EventDate], [AuthorisedBy], [AuthorisedDate], [MigrationSource3Id])
	SELECT @dateTimeNowOffset, 'MIGRATION', [noteId], 1 /* ePatientAdminNoteAuditEvent.Added */,
		NULL, @dateTimeNowOffset, NULL, NULL, [hospital_no]
	FROM #ApptNotes


INSERT INTO dbo.TagAssignment ([EntityId], [TagId], [MigrationSource4Id])
	SELECT [noteId], @tagId, [hospital_no]
	FROM #ApptNotes

DROP TABLE #ApptNotes
