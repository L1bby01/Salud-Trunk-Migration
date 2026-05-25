-- Patient Documents


/*

dbo.DHS_WL_LETTERS     dbo.DHS_CLINICAL_LETTERS     dbo.DHS_STANDARD_LETTERS     dbo.DHS_STA_LETTERS_CATEGORY
  [LETTER_TYPE]              [LETTER_TYPE]         [SLT_CODE] [CATEGORY_CODE]               [CODE]
        ^                          ^                    ^           ^                         ^
        |                          |                    |           |                         |
        -------------------------------------------------           ---------------------------

*/

IF COL_LENGTH('dbo.DocumentStorage', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DocumentStorage ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.DocumentStorage WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.DocumentMetaData', 'MigrationSource1Id') IS NULL BEGIN ALTER TABLE dbo.DocumentMetaData ADD [MigrationSource1Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.DocumentMetaData', 'MigrationSource2Id') IS NULL BEGIN ALTER TABLE dbo.DocumentMetaData ADD [MigrationSource2Id] INT DEFAULT NULL END
IF COL_LENGTH('dbo.DocumentMetaData', 'MigrationSource3Id') IS NULL BEGIN ALTER TABLE dbo.DocumentMetaData ADD [MigrationSource3Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.DocumentMetaData WHERE [MigrationSource1Id] IS NOT NULL OR [MigrationSource2Id] IS NOT NULL OR [MigrationSource3Id] IS NOT NULL 
GO

IF COL_LENGTH('dbo.DocumentTemplate', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.DocumentTemplate ADD [MigrationSourceId] VARCHAR(10) DEFAULT NULL END
GO
DELETE FROM dbo.DocumentTemplate WHERE [MigrationSourceId] IS NOT NULL
GO

DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)


-- set the view methods for the document types
UPDATE dbo.DocumentType SET [ViewMethod] = 2 /* eViewMethod.ImageViewer */
	WHERE [FileExtension] IN ('bmp', 'jpg', 'jpeg', 'png', 'tif', 'tiff')

UPDATE dbo.DocumentType SET [ViewMethod] = 3 /* eViewMethod.TitaniumDocumentViewer */
	WHERE [FileExtension] IN ('txt', 'tid')

UPDATE dbo.DocumentType SET [ViewMethod] = 4 /* eViewMethod.TitaniumOfficeViewer */
	WHERE [FileExtension] IN ('xls', 'xlsx', 'pdf', 'ppt', 'pptx', 'pps', 'ppsx', 'rtf', 'doc', 'docx')

-- Migration fails if a document has no extension, so create extension of .pdf if this is the case
UPDATE dbo.DHS_DOCUMENT_DETAILS SET [ORIGINAL_FILENAME] = [ORIGINAL_FILENAME] + '.pdf'
	WHERE CHARINDEX('.', ORIGINAL_FILENAME) = 0

-- documents
DECLARE @unknownFileTypeId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.DocumentType WHERE [FileExtension] = '???')
INSERT INTO dbo.DocumentMetaData ([Status], [PatientId], [Date], [Title], [Name], [UserId],
		[Size], [TypeId], [SignatureCount], [MigrationSource1Id])
	SELECT 2 /* DocStatus.Confirmed */, tPatient.[RecordNum],
		Tzdb.ConvertZone([DATE_STORED], @timezone, @timezone, 1, 1), [DOCUMENT_NAME],
		COALESCE([ORIGINAL_FILENAME], [DOCUMENT_NAME] + '.' + COALESCE(tDocumentType.[FileExtension], '.pdf')),
		tUser.[name], DATALENGTH([PHYSICAL_DOCUMENT]), COALESCE(tDocumentType.[Id], @unknownFileTypeId), 0, sDocumentDetails.[DOCUMENT_ID]
	FROM dbo.DHS_DOCUMENT_DETAILS AS sDocumentDetails
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[Code] COLLATE DATABASE_DEFAULT = sDocumentDetails.[HOSPITAL_NO]
	INNER JOIN dbo.WINLOGON AS tUser ON tUser.[name] COLLATE DATABASE_DEFAULT = sDocumentDetails.[USER_ID]
	LEFT JOIN dbo.DocumentType AS tDocumentType ON UPPER(tDocumentType.[FileExtension]) COLLATE DATABASE_DEFAULT = UPPER(RIGHT(sDocumentDetails.[ORIGINAL_FILENAME], CHARINDEX('.', REVERSE(sDocumentDetails.[ORIGINAL_FILENAME])) - 1))
	WHERE LEN(sDocumentDetails.[ORIGINAL_FILENAME]) > 0
/*
INSERT INTO dbo.DocumentStorage ([DocumentMetaDataId], [DocumentData], [MigrationSourceId])
	SELECT tDocumentMetaData.[Id], 
			sDocumentDetails.[PHYSICAL_DOCUMENT],
			tDocumentMetaData.[MigrationSource1Id]
	FROM dbo.DocumentMetaData AS tDocumentMetaData
	JOIN dbo.DHS_DOCUMENT_DETAILS AS sDocumentDetails ON sDocumentDetails.[DOCUMENT_ID] = tDocumentMetaData.[MigrationSource1Id]
*/
-- clinical letter templates
INSERT INTO dbo.DocumentTemplate ([Name], [Note], [ActiveStatus], [MigrationSourceId])
	SELECT [DESCRIPTION], [NOTES],
		0 /* active */, [LETTER_CODE]
	FROM dbo.DHS_STANDARD_LETTERS
	WHERE [ACT_STATUS] = -1


-- clinical letters
DECLARE @rtfDocumentTypeId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.DocumentType WHERE [FileExtension] = 'rtf' AND [Deleted] = 0)
INSERT INTO dbo.DocumentMetaData ([Status], [PatientId], [Date], [Title], [Name], [UserId],
		[Size], [TypeId], [SignatureCount], [MigrationSource2Id])
	SELECT  2 /* DocStatus.Confirmed */, tPatient.[RecordNum],
		Tzdb.ConvertZone([CREATED_DATE], @timezone, @timezone, 1, 1), COALESCE(sStandardLetters.[DESCRIPTION], 'ClinicalLetter'),
		COALESCE(sStandardLetters.[DESCRIPTION], 'ClinicalLetter') + '.rtf', tUser.[name], DATALENGTH(sClinicalLetters.[LETTER_TEXT]), @rtfDocumentTypeId, 0,
		sClinicalLetters.[LETTER_NO]
	FROM dbo.DHS_CLINICAL_LETTERS AS sClinicalLetters
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[Code] COLLATE DATABASE_DEFAULT = sClinicalLetters.[HOSPITAL_NO]
	INNER JOIN dbo.WINLOGON AS tUser ON tUser.[name] COLLATE DATABASE_DEFAULT = sClinicalLetters.[CREATED_BY]
	INNER JOIN dbo.Episode AS tEpisode ON tEpisode.[MigrationSourceId] COLLATE DATABASE_DEFAULT = sClinicalLetters.[EPISODE_NO]
	LEFT JOIN dbo.DHS_STANDARD_LETTERS AS sStandardLetters ON sStandardLetters.[SLT_CODE] = sClinicalLetters.[LETTER_TYPE] AND sStandardLetters.ACT_STATUS = -1
	where NULLIF(sClinicalLetters.LETTER_TEXT,'') is not null
/*
INSERT INTO dbo.DocumentStorage ([DocumentMetaDataId], [DocumentData], [MigrationSourceId])
	SELECT tDocumentMetaData.[Id], 
			CONVERT(VARBINARY(MAX), sClinicalLetters.[LETTER_TEXT]),
			tDocumentMetaData.[MigrationSource2Id]
			FROM dbo.DocumentMetaData AS tDocumentMetaData
	JOIN dbo.DHS_CLINICAL_LETTERS AS sClinicalLetters ON sClinicalLetters.[LETTER_NO] = tDocumentMetaData.[MigrationSource2Id]	
*/

-- waitlist letters
INSERT INTO dbo.DocumentMetaData ([Status], [PatientId], [Date], [Title], [Name], [UserId],
		[Size], [TypeId], [SignatureCount], [MigrationSource3Id])
	SELECT  2 /* DocStatus.Confirmed */, tPatient.[RecordNum],
		Tzdb.ConvertZone([PRN_PRINTED], @timezone, @timezone, 1, 1), coalesce(sStandardLetters.[DESCRIPTION], 'Waitlist Letter'), 
		coalesce(sStandardLetters.[DESCRIPTION], 'Waitlist Letter') + '.rtf', tUser.[name], DATALENGTH(sWaitListLetters.[LETTER_TEXT]), @rtfDocumentTypeId,
		0, sWaitListLetters.[LETTER_NO]
	FROM dbo.DHS_WL_LETTERS AS sWaitListLetters
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[Code] COLLATE DATABASE_DEFAULT = sWaitListLetters.[HOSPITAL_NO]
	INNER JOIN dbo.WINLOGON AS tUser ON tUser.[name] COLLATE DATABASE_DEFAULT = sWaitListLetters.[PRN_UPDATED_BY]
	LEFT JOIN dbo.DHS_STANDARD_LETTERS AS sStandardLetters ON sStandardLetters.[SLT_CODE] = sWaitListLetters.[LETTER_TYPE] AND sStandardLetters.ACT_STATUS = -1
	WHERE NULLIF(sWaitlistLetters.LETTER_TEXT,'') is not null
/*
INSERT INTO dbo.DocumentStorage ([DocumentMetaDataId], [DocumentData], [MigrationSourceId])
	SELECT tDocumentMetaData.[Id], 
			CONVERT(VARBINARY(MAX), sWaitListLetters.[LETTER_TEXT]),
			tDocumentMetaData.[MigrationSource3Id]
			FROM dbo.DocumentMetaData AS tDocumentMetaData
	JOIN dbo.DHS_WL_LETTERS AS sWaitListLetters ON sWaitListLetters.[LETTER_NO] = tDocumentMetaData.[MigrationSource3Id] 
*/
-- remove invalid filename characters / \ : * ? " < > and |, and also %, from document filenames
UPDATE dbo.DocumentMetaData SET [Name] = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE([Name], '%', ''), '|', ''), '>', ''), '<', ''), '"', ''), '?', ''), '*', ''), ':', ''), '/', ''), '\', '')
