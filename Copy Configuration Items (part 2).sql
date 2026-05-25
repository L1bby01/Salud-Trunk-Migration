-- read the timezone from the migration timezone temporary store
DECLARE @shortDateTimePattern AS NVARCHAR(1024) = (SELECT [ShortDateTimePattern] FROM dbo.MigrationConfigurationItemsTempStore)
DECLARE @DefaultLanguage AS uniqueidentifier = (SELECT la.Id FROM dbo.MigrationConfigurationItemsTempStore lt
						JOIN Language la on la.description = lt.defaultLanguage)
DECLARE @BuccalFacialRule AS NVARCHAR(100) = (SELECT BuccalFacialRule FROM dbo.MigrationConfigurationItemsTempStore)
DECLARE @PalatalLingualRule AS NVARCHAR(100) = (SELECT PalatalLingualRule FROM dbo.MigrationConfigurationItemsTempStore)
DECLARE @ToothNotation AS NVARCHAR(100) = (SELECT ToothNotation FROM dbo.MigrationConfigurationItemsTempStore)
DECLARE @ExpandSingleSurfaces AS BIT = (SELECT ExpandSingleSurfaces FROM dbo.MigrationConfigurationItemsTempStore)

-- read the timezone from the migration timezone temporary store
DECLARE @timezone AS VARCHAR(1024) = (SELECT [TimeZone] FROM dbo.MigrationConfigurationItemsTempStore)
IF NOT EXISTS (SELECT 1 FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE' AND [Deleted] = 0)
	INSERT INTO dbo.KeyValueStore ([GroupName],[Value],[Key]) VALUES (7, @timezone, 'TIMEZONE')
ELSE
	UPDATE dbo.KeyValueStore SET [Value] = @timezone WHERE [Key] = 'TIMEZONE' AND [Deleted] = 0

DECLARE @id AS UNIQUEIDENTIFIER = NEWID()
INSERT INTO dbo.Configuration ([Id], [ConfigurationKey], [ConfigDisplayType], [DatabaseOnly], [ValueConstraint], [ValueConstraintMessage])
	VALUES (@id, 'Configuration.System.Localisation.Default Short Date Time Pattern', 'DATEFORMATTEXTBOX', 1,
		'(?=.*d{1,2})(?=.*M{1,2})(?=.*(h{1,2}|H{1,2}))(?=.*m{1,2})(?=.*t{1,2})(?=.*y{4})((?:(?:y{4}|M{1,2}|d{1,2}|H{1,2}|h{1,2}|m{1,2}|t{1,2})[^a-zA-Z0-9]+){5}(?:y{4}|M{1,2}|d{1,2}|H{1,2}|h{1,2}|m{1,2}|t{1,2}))',
		'DateTime Format contains invalid characters')
INSERT INTO dbo.ConfigurationData ([ConfigId], [ConfigGroupId], [ConfigValue])
	VALUES (@id, '24CD5633-1862-4D0B-BF0A-F844076BEA8A', @shortDateTimePattern)

DECLARE @id2 AS UNIQUEIDENTIFIER = NEWID()
INSERT INTO dbo.Configuration  ([Id], [ConfigurationKey], [ConfigDisplayType], [DatabaseOnly], [ExternalReferenceType])
        VALUES (@Id2, 'Configuration.System.Localisation.Default Language', 'COMBOBOX_EXTERNAL_REF',0, 60)
INSERT INTO dbo.ConfigurationData ([ConfigId], [ConfigGroupId], [ConfigValue])
	VALUES (@id2, '24CD5633-1862-4D0B-BF0A-F844076BEA8A', @DefaultLanguage)

DECLARE @id3 AS UNIQUEIDENTIFIER = NEWID()
INSERT INTO dbo.Configuration ([Id], [ConfigurationKey], [ConfigDisplayType], [DatabaseOnly])
	VALUES (@id3, 'Configuration.Clinical.Chart.Buccal-Facial Surface Rule', 'RADIOGROUPBUTTON', 1)
INSERT INTO dbo.ConfigurationData ([ConfigId], [ConfigGroupId], [ConfigValue])
	VALUES (@id3, '24CD5633-1862-4D0B-BF0A-F844076BEA8A', @BuccalFacialRule)

DECLARE @id4 AS UNIQUEIDENTIFIER = NEWID()
INSERT INTO dbo.Configuration ([Id], [ConfigurationKey], [ConfigDisplayType], [DatabaseOnly])
	VALUES (@id4, 'Configuration.Clinical.Chart.Palatal-Lingual Surface Rule', 'RADIOGROUPBUTTON', 1)
INSERT INTO dbo.ConfigurationData ([ConfigId], [ConfigGroupId], [ConfigValue])
	VALUES (@id4, '24CD5633-1862-4D0B-BF0A-F844076BEA8A', @PalatalLingualRule)

DECLARE @id5 AS UNIQUEIDENTIFIER = NEWID()
INSERT INTO dbo.Configuration ([Id], [ConfigurationKey], [ConfigDisplayType], [DatabaseOnly])
	VALUES (@id5, 'Configuration.Clinical.Chart.Tooth Numbering', 'RADIOGROUPBUTTON', 1)
INSERT INTO dbo.ConfigurationData ([ConfigId], [ConfigGroupId], [ConfigValue])
	VALUES (@id5, '24CD5633-1862-4D0B-BF0A-F844076BEA8A', @ToothNotation)

DECLARE @id6 AS UNIQUEIDENTIFIER = NEWID()
INSERT INTO dbo.Configuration ([Id], [ConfigurationKey], [ConfigDisplayType], [DatabaseOnly])
	VALUES (@id6, 'Configuration.Clinical.Chart.Expand Single Surface Notation', 'CHECKBOX', 1)
INSERT INTO dbo.ConfigurationData ([ConfigId], [ConfigGroupId], [ConfigValue])
	VALUES (@id6, '24CD5633-1862-4D0B-BF0A-F844076BEA8A', @ExpandSingleSurfaces)

