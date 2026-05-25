UPDATE dbo.KeyValueStore SET [Value] = 'America/Toronto' WHERE [GroupName] = 7 AND [Key] = 'TIMEZONE' AND [Deleted] = 0
GO

-- save the short date time pattern in the target database to a new table
IF NOT EXISTS (SELECT 1 FROM SYS.OBJECTS WHERE OBJECT_ID = OBJECT_ID(N'dbo.MigrationConfigurationItemsTempStore') AND TYPE = N'U')
BEGIN
	CREATE TABLE MigrationConfigurationItemsTempStore
	(
		Timezone NVARCHAR(1024),
		ShortDateTimePattern NVARCHAR(1024),
		DefaultLanguage NVARCHAR(64),
		BuccalFacialRule NVARCHAR(100),
		PalatalLingualRule NVARCHAR(100),
		ToothNotation  NVARCHAR(100),
		ExpandSingleSurfaces BIT,
		AssumePocketDepthIsZero NVARCHAR(1024),
		AssumeRecessionIsZero NVARCHAR(1024)
	)
END
GO

DELETE FROM dbo.MigrationConfigurationItemsTempStore
GO

DECLARE @TimeZone AS NVARCHAR(1024) = (SELECT [Value] FROM dbo.KeyValueStore WHERE [GroupName] = 7 AND [Key] = 'TIMEZONE' AND [Deleted] = 0)


DECLARE @shortDateTimePattern AS NVARCHAR(1024) = (SELECT TOP 1 
						CASE WHEN [configValue] <> '' THEN [ConfigValue] ELSE 'dd/MM/yyyy' END 
						FROM dbo.Configuration AS tConfiguration
						INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
						WHERE [ConfigurationKey] = 'Configuration.System.Localisation.Default Short Date Time Pattern'
							AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)
DECLARE @DefaultLanguage AS NVARCHAR(64) = (SELECT TOP 1 
						CASE WHEN la.Id is not null then la.Description ELSE 'English' END 
						FROM dbo.Configuration AS tConfiguration
						INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
                                                INNER JOIN Language la on la.id = tConfigurationData.configValue
						WHERE [ConfigurationKey] = 'Configuration.System.Localisation.Default Language'
							AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

DECLARE @BuccalFacialRule AS NVARCHAR(100) = (SELECT TOP 1 tConfigurationData.ConfigValue
						FROM dbo.Configuration AS tConfiguration
						INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
						WHERE [ConfigurationKey] = 'Configuration.Clinical.Chart.Buccal-Facial Surface Rule'
							AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

DECLARE @PalatalLingualRule AS NVARCHAR(100) = (SELECT TOP 1 tConfigurationData.ConfigValue
						FROM dbo.Configuration AS tConfiguration
						INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
						WHERE [ConfigurationKey] = 'Configuration.Clinical.Chart.Palatal-Lingual Surface Rule'
							AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

DECLARE @ToothNotation AS NVARCHAR(100) = (SELECT TOP 1 tConfigurationData.ConfigValue
						FROM dbo.Configuration AS tConfiguration
						INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
						WHERE [ConfigurationKey] = 'Configuration.Clinical.Chart.Tooth Numbering'
							AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)

DECLARE @ExpandedNotation AS BIT = (SELECT TOP 1 tConfigurationData.ConfigValue
						FROM dbo.Configuration AS tConfiguration
						INNER JOIN ConfigurationData AS tConfigurationData ON tConfiguration.[Id] = tConfigurationData.[ConfigId]
						WHERE [ConfigurationKey] = 'Configuration.Clinical.Chart.Expand Single Surface Notation'
							AND tConfigurationData.[Deleted] = 0 AND tConfiguration.[Deleted] = 0)


DECLARE @assumePocketDepthIsZero AS NVARCHAR(1024) = (SELECT cd.[ConfigValue]
	FROM dbo.Configuration c
	INNER JOIN dbo.ConfigurationData cd ON c.[Id] = cd.[ConfigId]
	WHERE c.[ConfigurationKey] = 'Configuration.Clinical.Perio.Assume Pocket Depth is Zero')

DECLARE @assumeRecessionIsZero AS NVARCHAR(1024) = (SELECT cd.[ConfigValue]
	FROM dbo.Configuration c
	INNER JOIN dbo.ConfigurationData cd ON c.[Id] = cd.[ConfigId]
	WHERE c.[ConfigurationKey] = 'Configuration.Clinical.Perio.Assume Recession is Zero')

INSERT INTO dbo.MigrationConfigurationItemsTempStore (BuccalFacialRule, PalatalLingualRule, ToothNotation, ExpandSingleSurfaces, [TimeZone], [ShortDateTimePattern],
		[DefaultLanguage], [AssumePocketDepthIsZero], [AssumeRecessionIsZero]) 
	VALUES (@BuccalFacialRule, @PalatalLingualRule, @ToothNotation, @ExpandedNotation, @TimeZone, @shortDateTimePattern, @DefaultLanguage, @assumePocketDepthIsZero,
		@assumeRecessionIsZero)
GO
