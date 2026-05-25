-- Diary Notes
-- Important: If you run this script in SSMS, you will need to set the query execution timeout to zero


IF COL_LENGTH('dbo.PatientAdminNote', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PatientAdminNote ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientAdminNote WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.PatientAdminNoteEvent', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.PatientAdminNoteEvent ADD [MigrationSource2Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientAdminNoteEvent WHERE [MigrationSource2Id] IS NOT NULL
GO

IF COL_LENGTH('dbo.TagAssignment', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.TagAssignment ADD [MigrationSource2Id] VARCHAR(12) DEFAULT NULL END
GO
DELETE FROM dbo.TagAssignment WHERE [MigrationSource2Id] IS NOT NULL
GO

DROP INDEX IF EXISTS IX_PatientAdminNote_MigrationSource2Id ON PatientAdminNote
GO

-- get the id of the diary tag
IF NOT EXISTS (SELECT [Id] FROM dbo.Tag WHERE [Name] = 'Diary' AND [Category] = 2 /* eTagType.AdminNote */)
	INSERT INTO dbo.Tag ([Name], [Category]) VALUES (N'Diary', 2 /* eTagType.AdminNote */)
DECLARE @tagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag WHERE [Name] = 'Diary' AND [Category] = 2 /* eTagType.AdminNote */)


DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @dateTimeNowOffset AS DATETIMEOFFSET = Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1)

	-- patient admin notes

	INSERT INTO dbo.PatientAdminNote ([CreatedDate], [PatientId], [Note], [Header], [Sticky], [Clinic],
			[Status], [UserId], [MigrationSource2Id])
		SELECT Tzdb.ConvertZone(diaryNotes.[CREATED_DATE], @timezone, @timezone, 1, 1),
			d.[RecordNum], diaryNotes.[NOTES], COALESCE(diaryNotes.[SUBJECT], ''), 0, 'UDH',
			1 /* ePatientAdminNoteStatus.Active */, diaryNotes.CREATED_BY, diaryNotes.DIARY_NOTES_REF_NO
		FROM DHS_CHART_DIARY_NOTES AS diaryNotes 
		JOIN DEBTOR4 d ON diaryNotes.HOSPITAL_NO = d.code AND d.Deleted = 0
		WHERE LEN(diaryNotes.NOTES) > 0

	CREATE INDEX IX_PatientAdminNote_MigrationSource2Id ON PatientAdminNote (MigrationSource2Id) INCLUDE (Id)

	-- add patient admin note event
	INSERT INTO dbo.PatientAdminNoteEvent ([CreatedDate], [EventBy], [PatientAdminNoteId], [EventType],
			[EventDetails], [EventDate], [AuthorisedBy], [AuthorisedDate], [MigrationSource2Id])
		SELECT @dateTimeNowOffset, 'MIGRATION', pa.Id, 1 /* ePatientAdminNoteAuditEvent.Added */, NULL,
			Tzdb.ConvertZone(dn.CREATED_DATE, @timezone, @timezone, 1, 1), NULL, NULL, pa.MigrationSource2Id
		FROM PatientAdminNote pa 
		JOIN DHS_CHART_DIARY_NOTES dn on pa.MigrationSource2Id = dn.DIARY_NOTES_REF_NO

	-- edit patient admin note events
	INSERT INTO dbo.PatientAdminNoteEvent ([CreatedDate], [EventBy], [PatientAdminNoteId], [EventType],
			[EventDetails], [EventDate], [AuthorisedBy], [AuthorisedDate], [MigrationSource2Id])
		SELECT @dateTimeNowOffset, dn.LAST_UPDATED_BY, pa.Id, 4 /* ePatientAdminNoteAuditEvent.Edited */,
			NULL, Tzdb.ConvertZone(dn.LAST_UPDATED_DATE, @timezone, @timezone, 1, 1), NULL, NULL, pa.MigrationSource2Id
		FROM PatientAdminNote pa 
		JOIN DHS_CHART_DIARY_NOTES dn on pa.MigrationSource2Id = dn.DIARY_NOTES_REF_NO
		WHERE LEN(dn.LAST_UPDATED_BY) > 0 AND dn.LAST_UPDATED_DATE IS NOT NULL

	-- patient admin note authorisation events
	INSERT INTO dbo.PatientAdminNoteEvent ([CreatedDate], [EventBy], [PatientAdminNoteId], [EventType],
			[EventDetails], [EventDate], [AuthorisedBy], [AuthorisedDate], [MigrationSource2Id])
		SELECT @dateTimeNowOffset, dn.AUTHORISED_BY, pa.Id, 4 /* ePatientAdminNoteAuditEvent.Edited */,
			'Authorised by ' + dn.AUTHORISED_BY + ' on ' + CONVERT(VARCHAR(40), dn.AUTHORISED_DATE, 103)
				+ ' at ' + CONVERT(VARCHAR(40), dn.AUTHORISED_DATE, 8) + '.',
			Tzdb.ConvertZone(dn.AUTHORISED_DATE, @timezone, @timezone, 1, 1), dn.AUTHORISED_BY,
			Tzdb.ConvertZone(dn.AUTHORISED_DATE, @timezone, @timezone, 1, 1), pa.MigrationSource2Id
		FROM PatientAdminNote pa 
		JOIN DHS_CHART_DIARY_NOTES dn on pa.MigrationSource2Id = dn.DIARY_NOTES_REF_NO
		WHERE LEN(dn.AUTHORISED_BY) > 0 AND dn.AUTHORISED_DATE IS NOT NULL 

	-- tag assignment
	INSERT INTO dbo.TagAssignment ([EntityId], [TagId], [MigrationSource2Id])
		SELECT Id, @tagId, MigrationSource2Id
		FROM PatientAdminNote AS diaryNotes

DROP INDEX IF EXISTS IX_PatientAdminNote_MigrationSource2Id ON PatientAdminNote
GO

-- representative data from this migration - run this before and after making any optimisations, outputting
-- 'results to file', then compare the before and after files to verify that the optimisation hasn't
-- introduced any changes to the data
/*
SELECT [CreatedDate], [PatientId], [Note], [Header], [Sticky], [Clinic], [Status], [UserId], [MigrationSource2Id]
	FROM dbo.PatientAdminNote
	WHERE [MigrationSource2Id] IS NOT NULL
	ORDER BY [CreatedDate], [PatientId], [MigrationSource2Id]

SELECT [EventBy], [EventType], [EventDetails], [EventDate], [AuthorisedBy], [AuthorisedDate],
		[MigrationSource2Id]
	FROM dbo.PatientAdminNoteEvent
	WHERE [MigrationSource2Id] IS NOT NULL
	ORDER BY [EventDate], [AuthorisedDate], [EventType], [MigrationSource2Id]
*/
