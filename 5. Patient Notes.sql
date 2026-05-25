-- Patient Notes


IF COL_LENGTH('dbo.PatientAdminNoteEvent', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.PatientAdminNoteEvent ADD [MigrationSource1Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientAdminNoteEvent WHERE [MigrationSource1Id] IS NOT NULL

IF COL_LENGTH('dbo.PatientAdminNote', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.PatientAdminNote ADD [MigrationSource1Id] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.PatientAdminNote WHERE [MigrationSource1Id] IS NOT NULL

IF COL_LENGTH('dbo.TagAssignment', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.TagAssignment ADD [MigrationSource1Id] VARCHAR(12) DEFAULT NULL END
GO
DELETE FROM dbo.TagAssignment WHERE [MigrationSource1Id] IS NOT NULL
GO

-- get the id of the general tag
IF NOT EXISTS (SELECT [Id] FROM dbo.Tag WHERE [Name] = 'General' AND [Category] = 2 /* eTagType.AdminNote */)
	INSERT INTO dbo.Tag ([Name], [Category]) VALUES (N'General', 2 /* eTagType.AdminNote */)
DECLARE @tagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag WHERE [Name] = 'General' AND [Category] = 2 /* eTagType.AdminNote */)

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
DECLARE @dateTimeNowOffset AS DATETIMEOFFSET = Tzdb.ConvertZone(GETDATE(), @timezone, @timezone, 1, 1)

DECLARE @number AS VARCHAR(10), @note AS VARCHAR(MAX), @saludId AS VARCHAR(10)

DECLARE curPatient CURSOR FOR 
	SELECT [HOSPITAL_NO], [NOTES], [HOSPITAL_NO]
	FROM dbo.DHS_PATIENT_INFO 
	WHERE [NOTES] IS NOT NULL

OPEN curPatient

FETCH NEXT FROM curPatient INTO @number, @note, @saludId

WHILE @@FETCH_STATUS = 0
BEGIN
	DECLARE @debtorRecordNum AS VARCHAR(25) = (SELECT TOP 1 [RecordNum] FROM dbo.DEBTOR4 WHERE [code] = @number AND [Deleted] = 0)
	
	-- patient admin note
	DECLARE @noteId AS UNIQUEIDENTIFIER = NEWID()

	INSERT INTO dbo.PatientAdminNote ([Id], [CreatedDate], [PatientId], [Note], [Header], [Sticky], [Clinic], [Status],
			[UserId], [MigrationSource1Id])
		VALUES (@noteId, @dateTimeNowOffset, @debtorRecordNum, dbo.fnSaludMigration_RTF2TXT(@note),
			N'Migrated Note', 0, '1.1', 1 /* active */, 'MIGRATION', @saludId)

	INSERT INTO dbo.PatientAdminNoteEvent ([CreatedDate], [EventBy], [PatientAdminNoteId], [EventType], [EventDetails],
			[EventDate], [AuthorisedBy], [AuthorisedDate], [MigrationSource1Id])
		VALUES (@dateTimeNowOffset, 'MIGRATION', @noteId, 1, NULL, @dateTimeNowOffset, NULL, NULL, @saludId)

	-- tag assignment
	INSERT INTO dbo.TagAssignment ([EntityId], [TagId], [MigrationSource1Id])
		VALUES (@noteId, @tagId, @saludId)

	FETCH NEXT FROM curPatient INTO @number, @note, @saludId
END

CLOSE curPatient
DEALLOCATE curPatient
