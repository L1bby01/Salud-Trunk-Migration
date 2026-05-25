-- Allergies


IF COL_LENGTH('dbo.AdverseReactionAgent', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AdverseReactionAgent ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.AdverseReactionAgent WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.PatientAllergy', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.PatientAllergy ADD [MigrationSourceId] INT DEFAULT NULL END
GO
DELETE FROM dbo.PatientAllergy WHERE [MigrationSourceId] IS NOT NULL
GO

IF COL_LENGTH('dbo.AdverseReactionType', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.AdverseReactionType ADD [MigrationSourceId] VARCHAR(11) DEFAULT NULL END
GO
DELETE FROM dbo.AdverseReactionType WHERE [MigrationSourceId] IS NOT NULL
GO


DECLARE @timezone AS NVARCHAR(100) = (SELECT TOP 1 [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [GroupName] = 7)

-- adverse reaction agents
;WITH DrugWithRowNumber AS (
	SELECT [IS_ACTIVE], [TYPE_ID], [DRUG_ID], [DRUG_NAME], ROW_NUMBER() OVER (PARTITION BY [DRUG_NAME] ORDER BY [DRUG_ID]) AS RowNum
		FROM dbo.DHS_DRUG)
	INSERT INTO dbo.AdverseReactionAgent ([Name], [MedicationId], [MedicationIngredientId], [ActiveStatus], [MigrationSourceId])
		SELECT CASE 
				WHEN RowNum = 1 THEN LTRIM(RTRIM([DRUG_NAME]))
				ELSE LTRIM(RTRIM([DRUG_NAME])) + ' (' + CAST(RowNum AS VARCHAR(10)) + ')'
			END,
			tMedicine.[Id], tIngredient.[Id], CASE WHEN DrugWithRowNumber.[IS_ACTIVE] = -1 THEN 0 ELSE 1 END, DrugWithRowNumber.[DRUG_ID]
	FROM DrugWithRowNumber
	INNER JOIN dbo.DHS_DRUG_PRODUCTS AS sDrugProduct ON sDrugProduct.[DRUG_ID] = DrugWithRowNumber.[DRUG_ID]
	LEFT JOIN dbo.RxMedicine AS tMedicine ON tMedicine.[MigrationSourceId] = sDrugProduct.[PRODUCT_ID]
	LEFT JOIN dbo.RxMedIngredient AS tIngredient ON tIngredient.[MigrationSourceId] = DrugWithRowNumber.[DRUG_ID]
	LEFT JOIN dbo.AdverseReactionAgent AS tAdverseReactionAgent ON tAdverseReactionAgent.[Name] COLLATE DATABASE_DEFAULT = [DRUG_NAME]
	WHERE tAdverseReactionAgent.[Name] IS NULL


-- 'unknown' adverse reaction type
DECLARE @unknownName AS NVARCHAR(256) = CASE WHEN @timezone = 'America/Toronto' THEN 'Inconnu' ELSE 'Unknown' END
DECLARE @reactionUnknownId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.AdverseReactionType WHERE [Name] = @unknownName)
IF @reactionUnknownId IS NULL
BEGIN
	SET @reactionUnknownId = NEWID()
	INSERT INTO dbo.AdverseReactionType ([Id], [Name], [ActiveStatus], [MigrationSourceId])
		VALUES (@reactionUnknownId, @unknownName, 0 /* active */, 'Unknown')
END


-- patient allergies where there is a drug
INSERT INTO dbo.PatientAllergy ([PatientId], [DateEntered], [Status], [UserId], [DateOfOnset],
		[AgentId], [ReactionId], [MigrationSourceId])
	SELECT tPatient.[RecordNum], Tzdb.ConvertZone([DATE_INSERTED], @timezone, @timezone, 1, 1),
		CASE WHEN [DATE_REMOVED] IS NULL THEN 0 /* active */ ELSE 1000 /* voided */ END, tUser.[name],
		CAST([DATE_INSERTED] AS VARCHAR(MAX)), tAgent.[Id], @reactionUnknownId, sAllergies.[ALLERGY_ID]
	FROM dbo.DHS_PAT_ALLERGIES AS sAllergies
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sAllergies.[HOSPITAL_NO]
	INNER JOIN dbo.WINLOGON AS tUser ON tUser.[name] COLLATE DATABASE_DEFAULT = sAllergies.[CREATED_BY]
	INNER JOIN dbo.DHS_PAT_ALLERGIES_DRUGS AS sAllergiesDrugs ON sAllergiesDrugs.[ALLERGY_ID] = sAllergies.[ALLERGY_ID]
	INNER JOIN dbo.DHS_DRUG AS sDrug ON sDrug.[DRUG_ID] = sAllergiesDrugs.[DRUG_ID]
	INNER JOIN dbo.AdverseReactionAgent AS tAgent ON tAgent.[MigrationSourceId] = sDrug.[DRUG_ID]


-- patient allergies where there is some other allergy

-- 'other' adverse reaction agent
DECLARE @otherName AS NVARCHAR(256) = CASE WHEN @timezone = 'America/Toronto' THEN 'Autres' ELSE 'Other' END
DECLARE @agentOtherId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.AdverseReactionAgent WHERE [Name] = @otherName)
IF @agentOtherId IS NULL
BEGIN
	SET @agentOtherId = NEWID()
	INSERT INTO dbo.AdverseReactionAgent ([Id], [Name], [ActiveStatus], [MigrationSourceId])
		VALUES (@agentOtherId, @otherName, 0 /* active */, 0)
END

INSERT INTO dbo.PatientAllergy ([PatientId], [DateEntered], [Status], [UserId], [DateOfOnset],
		[AgentId], [ReactionId], [AdditionalDetails], [MigrationSourceId])
	SELECT tPatient.[RecordNum], Tzdb.ConvertZone([DATE_INSERTED], @timezone, @timezone, 1, 1),
		CASE WHEN [DATE_REMOVED] IS NULL THEN 0 /* active */ ELSE 1000 /* voided */ END, tUser.[name],
		CAST([DATE_INSERTED] AS VARCHAR(MAX)), @agentOtherId, @reactionUnknownId, sAllergies.[OTHER_ALLERGIES],
		sAllergies.[ALLERGY_ID]
	FROM dbo.DHS_PAT_ALLERGIES AS sAllergies
	INNER JOIN dbo.DEBTOR4 AS tPatient ON tPatient.[code] COLLATE DATABASE_DEFAULT = sAllergies.[HOSPITAL_NO]
	INNER JOIN dbo.WINLOGON AS tUser ON tUser.[name] COLLATE DATABASE_DEFAULT = sAllergies.[CREATED_BY]
	WHERE LEN(sAllergies.[OTHER_ALLERGIES]) > 0
