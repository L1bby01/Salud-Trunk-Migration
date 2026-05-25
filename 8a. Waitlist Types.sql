-- Waitlist Types and Waitlist Priorities


IF COL_LENGTH('dbo.WaitlistType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.WaitlistType ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.WaitlistType WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.WaitlistPriority', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.WaitlistPriority ADD [MigrationSourceId] VARCHAR(4) DEFAULT NULL END
GO
DELETE FROM dbo.WaitlistPriority WHERE [MigrationSourceId] IS NOT NULL
GO

-- waitlist types are only migrated if there were no waitlist types provided by the target database
IF (SELECT COUNT(1) FROM dbo.WaitlistType) = 0
BEGIN
	-- waitlist types
	INSERT INTO dbo.WaitlistType ([Description], [ReferenceCode], [ListType], [PriorityStatus], [Subclass1Status],
			[Subclass1CategoryStatus], [Subclass2Status], [TreatmentNeedStatus], [SuitabilityStatus], [MigrationSourceId])
		SELECT COALESCE(sWaitingList.[DESCRIPTION],sWaitingList.[CODE]), sWaitingList.[CODE], 2 /* eWaitlistListType.Treatment */,
			0 /* ePropertyRequiredStatus.Disable */, 0 /* ePropertyRequiredStatus.Disable */, 0 /* ePropertyRequiredStatus.Disable */,
			0 /* ePropertyRequiredStatus.Disable */, 1 /* ePropertyRequiredStatus.Optional */, 1 /* ePropertyRequiredStatus.Optional */,
			sWaitingList.[CODE]
		FROM dbo.DHS_WAITING_LISTS AS sWaitingList
		INNER JOIN dbo.DHS_WAITING_LISTS_TYPE AS sWaitingListType ON sWaitingListType.[CODE] = sWaitingList.[TYPE]
		LEFT JOIN dbo.WaitListType AS tWaitlistType ON tWaitlistType.[Description] = COALESCE(sWaitingList.[DESCRIPTION], sWaitingList.[CODE])
		WHERE sWaitingListType.[IS_RECALL] = 0 AND tWaitlistType.[Id] IS NULL
END

-- waitlist priorities are only migrated if there were no waitlist priorities provided by the target database
IF (SELECT COUNT(1) FROM dbo.WaitlistPriority) = 0
BEGIN
	-- waitlist priorities
	INSERT INTO dbo.WaitlistPriority ([WaitlistTypeId], [Description], [DisplayOrder], [MigrationSourceId])
		SELECT tWaitListType.[Id], sWaitListPriorities.[PRIORITY] + ' - ' + COALESCE (sWaitListPriorities.[DESCRIPTION], ''),
			NULL, [CODE]
		FROM dbo.DHS_WAITING_LIST_PRIORITIES AS sWaitListPriorities
		INNER JOIN dbo.WaitlistType AS tWaitListType ON tWaitListType.[MigrationSourceId] = sWaitListPriorities.[CODE] COLLATE SQL_Latin1_General_CP1_CI_AS
END
