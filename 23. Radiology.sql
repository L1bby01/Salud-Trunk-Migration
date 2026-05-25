-- Radiology (x-rays)


IF COL_LENGTH('dbo.OrderTypeEntity', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.OrderTypeEntity ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.OrderTypeEntity WHERE [MigrationSourceId] IS NOT NULL

IF COL_LENGTH('dbo.OrderDetail', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.OrderDetail ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.OrderDetail WHERE [MigrationSourceId] IS NOT NULL

IF COL_LENGTH('dbo.Encounter', 'MigrationSource5Id') IS NULL BEGIN ALTER TABLE dbo.Encounter ADD [MigrationSource5Id] INT DEFAULT NULL END
GO
DELETE FROM dbo.Encounter WHERE [MigrationSource5Id] IS NOT NULL

IF COL_LENGTH('dbo.OrderNote', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.OrderNote ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.OrderNote WHERE [MigrationSourceId] IS NOT NULL


-- order types are only migrated if there were no order types provided by the target database
IF (SELECT COUNT(1) FROM dbo.OrderTypeEntity) = 0
BEGIN
	;WITH DistinctRadioXrayTypes AS
	(
		SELECT sRadioXrayType.[DESCRIPTION], sRadioXrayType.[IS_ACTIVE], sRadioXrayType.[REFERENCE_NO],
			ROW_NUMBER() OVER (
				PARTITION BY sRadioXrayType.[DESCRIPTION] 
				ORDER BY CASE sRadioXrayType.[IS_ACTIVE] WHEN 0 THEN 1 /* prefer active rows */ ELSE 2 END
			) AS rowNumber
		FROM dbo.DHS_RADIO_XRAY_TYPES AS sRadioXrayType
	)
	INSERT INTO dbo.OrderTypeEntity ([OrderTypeName], [RequiresScheduling], [VerifiedBy], [ActionedBy], [ActionedLocation],
			[ReportingProvider], [ReportingLocation], [ActiveStatus], [MigrationSourceId])
		SELECT distinctRadioXrayTypes.[DESCRIPTION], 0, 1 /* eOrderTypeVerifiedBy.Optional */, 1 /* eOrderTypeRadio.Optional */,
			1 /* eOrderTypeRadio.Optional */, 1 /* eOrderTypeRadio.Optional */, 1 /* eOrderTypeRadio.Optional */,
			CASE WHEN distinctRadioXrayTypes.[IS_ACTIVE] = -1 THEN 0 /* eActiveStatus.Active */ ELSE 2 /* eActiveStatus.Inactive */ END,
			distinctRadioXrayTypes.[REFERENCE_NO]
		FROM DistinctRadioXrayTypes AS distinctRadioXrayTypes
		LEFT JOIN dbo.OrderTypeEntity AS tOrderTypeEntity ON tOrderTypeEntity.[OrderTypeName] COLLATE DATABASE_DEFAULT = distinctRadioXrayTypes.[DESCRIPTION]
		WHERE distinctRadioXrayTypes.rowNumber = 1
			AND tOrderTypeEntity.[OrderTypeName] IS NULL
END

-- order details - create encounters  
DECLARE @encounterTypeId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.EncounterType WHERE [Description] = 'Migration')
DECLARE @workflowId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Workflow WHERE [Name] = 'Migration' AND [Deleted] = 0)
INSERT INTO dbo.Encounter ([EncounterDate], [EncounterNumber], [Status], [AuthStatus], [EpisodeId], [EncounterTypeId],
		[ProviderId], [ClinicId], [AppointmentId], [WorkflowId], [UserId], [MigrationSource5Id])
	SELECT [DATE_INSERTED], 1 /* will be re-numbered in a later migration */, 1 /* eEncounterStatus.Closed */,
		0 /* eAuthorisationStatus.NotRequired */, [EpisodeId], @encounterTypeId, [OPERATOR], 'UDH', NULL,
		@workflowId, [RECORDED_BY], [REQUEST_ID]
	FROM (
		SELECT
			sRadioRequest.[DATE_INSERTED],
			sRadioRequest.[OPERATOR],
			sRadioRequest.[RECORDED_BY],
			sRadioRequest.[REQUEST_ID],
			tEpisode.[Id] AS EpisodeId,
			ROW_NUMBER() OVER (
				PARTITION BY sRadioRequest.[REQUEST_ID]
				ORDER BY sRadioRequest.[DATE_INSERTED]
			) AS rn
		FROM dbo.DHS_RADIO_REQUESTS AS sRadioRequest
		INNER JOIN dbo.DHS_RADIO_REQ_XRAYS AS sRadioRequestXray ON sRadioRequestXray.[REQUEST_ID] = sRadioRequest.[REQUEST_ID]
		INNER JOIN dbo.DHS_RADIO_XRAY_TYPES AS sRadioXrayType ON sRadioXrayType.[REFERENCE_NO] = sRadioRequestXray.[XRAY_TYPE_ID]
		INNER JOIN dbo.OrderTypeEntity AS tOrderTypeEntity ON tOrderTypeEntity.[OrderTypeName] = sRadioXrayType.[DESCRIPTION]
			OR (sRadioXrayType.[DESCRIPTION] = 'Rétro Coronaire Enfant' AND tOrderTypeEntity.[OrderTypeName] = 'Rétro coronaire (enfant)')
		INNER JOIN dbo.Episode AS tEpisode ON tEpisode.[MigrationSourceId] = sRadioRequest.[EPISODE_NO]
		WHERE NOT EXISTS (
			SELECT 1
			FROM dbo.Encounter AS tEncounter
			WHERE tEncounter.[Deleted] = 0
			  AND tEncounter.[EpisodeId] = tEpisode.[Id]
			  AND CAST(tEncounter.[EncounterDate] AS DATE) = CAST(sRadioRequest.[DATE_INSERTED] AS DATE)
			  AND tEncounter.[ProviderId] = sRadioRequest.[OPERATOR]
		)
	) x
	WHERE x.rn = 1

-- order details
DECLARE @orderTypeEntityId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.OrderTypeEntity WHERE [OrderTypeName] = 'Radiographies' AND [ActiveStatus] = 0)
DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)
;WITH RankedByAuthorisedOnXRays AS
(
	SELECT
		x.*,
		ROW_NUMBER() OVER (
			PARTITION BY x.REQUEST_ID
			ORDER BY x.[AUTHORISED_ON] DESC
		) AS rn
	FROM dbo.DHS_RADIO_REQ_XRAYS x
),
RankedByTakenOnXRays AS
(
	SELECT
		x.*,
		ROW_NUMBER() OVER (
			PARTITION BY x.REQUEST_ID
			ORDER BY x.[TAKEN_ON] DESC
		) AS rn
	FROM dbo.DHS_RADIO_REQ_XRAYS x
)
	INSERT INTO dbo.OrderDetail ([OrderTypeEntityId], [RepeatOrder], [OrderStatus], [EpisodeId], [EncounterId], [PatientId],
		[CreatedDate], [OrderGenerated], [OrderStarted], [OrderCompleted], [OrderingProvider], [EnteredBy], [VerifiedBy],
		[ActionedBy], [ReportingProvider], [OrderNumber], [AccessionNumber], [AuthStatus], [SubmissionEFormReferenceId],
		[MigrationSourceId])
	SELECT
		@orderTypeEntityId,
		0,
		CASE
			WHEN MIN(CASE WHEN sRadioRequestXray.[TAKEN_BY] IS NOT NULL 
					AND sRadioRequestXray.[TAKEN_ON] IS NOT NULL THEN 1 ELSE 0 END) = 1
				THEN 4 /* eOrderTrackingStatus.Complete */
			ELSE 1 /* eOrderTrackingStatus.Submitted */
		END,
		MAX(tEpisode.[Id]),
		MAX(encounterMatch.[Id]),
		MAX(tEpisode.[PatientId]),
		Tzdb.ConvertZone(MIN(sRadioRequest.[DATE_CREATED]), @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone(MIN(sRadioRequest.[DATE_CREATED]), @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone(MIN(minTakenOn.[OrderStarted]), @timezone, @timezone, 1, 1),
		Tzdb.ConvertZone(MAX(maxTakenOn.[OrderCompleted]), @timezone, @timezone, 1, 1),
		MAX(sRadioRequest.[OPERATOR]),
		MAX(sRadioRequest.[RECORDED_BY]),
		recentAuthorisedXray.[AUTHORISED_BY],
		recentTakenXray.[TAKEN_BY],
		MAX(sRadioRequest.[RADIOLOGIST]),
		sRadioRequest.[REQUEST_ID],
		MIN(sRadioRequestXray.[ACCESSION_NUMBER]),
		CASE
			WHEN MIN(CASE WHEN sRadioRequestXray.[AUTHORISED_BY] IS NOT NULL 
						   AND sRadioRequestXray.[AUTHORISED_ON] IS NOT NULL THEN 1 ELSE 0 END) = 1
				THEN 2 /* eAuthorisationStatus.Complete */
			WHEN MIN(CASE WHEN sRadioRequestXray.[TAKEN_BY] IS NOT NULL 
						   AND sRadioRequestXray.[TAKEN_ON] IS NOT NULL THEN 1 ELSE 0 END) = 1
				THEN 0 /* eAuthorisationStatus.NotRequired */
			ELSE 1 /* eAuthorisationStatus.Pending */
		END,
		NULL,
		sRadioRequest.[REQUEST_ID]
	FROM dbo.DHS_RADIO_REQUESTS AS sRadioRequest
	INNER JOIN RankedByAuthorisedOnXRays AS sRadioRequestXray ON sRadioRequestXray.[REQUEST_ID] = sRadioRequest.[REQUEST_ID]
	LEFT JOIN RankedByAuthorisedOnXRays AS recentAuthorisedXray ON recentAuthorisedXray.[REQUEST_ID] = sRadioRequest.[REQUEST_ID] AND recentAuthorisedXray.[rn] = 1
	LEFT JOIN RankedByTakenOnXRays AS recentTakenXray ON recentTakenXray.[REQUEST_ID] = sRadioRequest.[REQUEST_ID] AND recentTakenXray.[rn] = 1
	INNER JOIN (
		SELECT [REQUEST_ID], MIN([TAKEN_ON]) AS OrderStarted
		FROM dbo.DHS_RADIO_REQ_XRAYS
		GROUP BY [REQUEST_ID]
	) AS minTakenOn ON minTakenOn.[REQUEST_ID] = sRadioRequest.[REQUEST_ID]
	LEFT JOIN (
		SELECT r.[REQUEST_ID], CASE 
			WHEN MAX(CASE WHEN r.[REPORT_NOTES_RTF] IS NOT NULL THEN 1 END) = 1 THEN MAX(x.[TAKEN_ON]) ELSE NULL
			END AS OrderCompleted
		FROM dbo.DHS_RADIO_REQUESTS r
		INNER JOIN dbo.DHS_RADIO_REQ_XRAYS x ON x.[REQUEST_ID] = r.[REQUEST_ID]
		GROUP BY r.[REQUEST_ID]
	) AS maxTakenOn ON maxTakenOn.[REQUEST_ID] = sRadioRequest.[REQUEST_ID]
	INNER JOIN dbo.Episode AS tEpisode ON tEpisode.[MigrationSourceId] = sRadioRequest.[EPISODE_NO]
	OUTER APPLY (
		SELECT TOP 1 tEncounter.[Id]
		FROM dbo.Encounter AS tEncounter
		WHERE tEncounter.[Deleted] = 0
			AND tEncounter.[EpisodeId] = tEpisode.[Id]
			AND CAST(tEncounter.[EncounterDate] AS DATE) = CAST(sRadioRequest.[DATE_INSERTED] AS DATE)
			AND tEncounter.[ProviderId] = sRadioRequest.[OPERATOR]
		ORDER BY CASE 
			WHEN tEncounter.[EncounterDate] = sRadioRequest.[DATE_INSERTED] THEN 0 ELSE 1 END
	) AS encounterMatch
	GROUP BY sRadioRequest.[REQUEST_ID], recentAuthorisedXray.[AUTHORISED_BY], recentTakenXray.[TAKEN_BY]


-- create an order note for each x-ray associated with an order detail
DECLARE @shortDateTimePattern AS NVARCHAR(100) = (SELECT TOP 1 [ConfigValue] 
	FROM dbo.Configuration AS tConfiguration
	INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
	WHERE [ConfigurationKey] = 'Configuration.System.Localisation.Default Short Date Time Pattern'
		AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

INSERT INTO dbo.OrderNote ([Created], [OrderDetailId], [PatientId], [Status], [UserId], [Note], [MigrationSourceId])
	SELECT Tzdb.ConvertZone([XRAY_DATE_INSERTED], @timezone, @timezone, 1, 1), tOrderDetail.[Id], tOrderDetail.[PatientId],
		1 /* eOrderNoteStatus.Active */, sRadioRequestXray.[XRAY_RECORDED_BY], 
		'X-ray' + 
		CASE
			WHEN sRadioRequestXray.[TAKEN_BY] IS NOT NULL THEN CHAR(13) + CHAR(10) + 'Taken by ' + sRadioRequestXray.[TAKEN_BY]
				+ ' on ' + FORMAT(Tzdb.ConvertZone(sRadioRequestXray.[TAKEN_ON], @timezone, @timezone, 1, 1), @shortDateTimePattern)
			ELSE ''
		END + 
		CASE
			WHEN sRadioRequestXray.[AUTHORISED_BY] IS NOT NULL THEN CHAR(13) + CHAR(10) + 'Authorised by ' + sRadioRequestXray.[AUTHORISED_BY]
				+ ' on ' + FORMAT(Tzdb.ConvertZone(sRadioRequestXray.[AUTHORISED_ON], @timezone, @timezone, 1, 1), @shortDateTimePattern)
			ELSE ''
		END,
		sRadioRequestXray.[XRAY_ID]
	FROM dbo.DHS_RADIO_REQ_XRAYS AS sRadioRequestXray
	INNER JOIN dbo.OrderDetail AS tOrderDetail ON tOrderDetail.[MigrationSourceId] = sRadioRequestXray.[REQUEST_ID]
