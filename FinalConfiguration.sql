DECLARE @medicalDoctorTagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag
	WHERE [Category] = 5 /* eTagType.ContactType */ AND [Name] = 'Medical Doctor' AND [Deleted] = 0)

IF @medicalDoctorTagId IS NOT NULL
	UPDATE configurationData
		SET configurationData.[ConfigValue] = @medicalDoctorTagId
		FROM dbo.ConfigurationData AS configurationData
		INNER JOIN dbo.Configuration AS configuration ON configuration.[Id] = configurationData.[ConfigId]
		WHERE configuration.[ConfigurationKey] = 'Configuration.External Contacts.Tags.Doctor Tag'

DECLARE @generalDentistTagId AS UNIQUEIDENTIFIER = (SELECT [Id] FROM dbo.Tag
	WHERE [Category] = 5 /* eTagType.ContactType */ AND [Name] = 'General Dentist' AND [Deleted] = 0)

IF @generalDentistTagId IS NOT NULL
	UPDATE configurationData
		SET configurationData.[ConfigValue] = @generalDentistTagId
		FROM dbo.ConfigurationData AS configurationData
		INNER JOIN dbo.Configuration AS configuration ON configuration.[Id] = configurationData.[ConfigId]
		WHERE configuration.[ConfigurationKey] = 'Configuration.External Contacts.Tags.General Dentist Tag'

DECLARE @NextSequenceNumber int = (select max(cast (code as int)) from debtor4) + 1
DECLARE @SQL Varchar(2000)

set @SQL = 'ALTER SEQUENCE dbo.Patient_Number RESTART WITH ' + CAST(@NextSequenceNumber as VARCHAR(10))
EXECUTE(@SQL)

-- the view 'EpisodeLinkWithDescription' does not work correctly, probably due to an issue with schema binding
-- or metadata dependency caching - refreshing the view fixes the issue
EXECUTE sp_refreshview 'vwTitanium_EpisodeLinkWithDescription'

-- delete the temporary migration store for the timezone
DROP TABLE dbo.MigrationConfigurationItemsTempStore
GO

