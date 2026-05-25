-- Configuration Groups


-- remove all migrated configuration group memberships
IF COL_LENGTH('dbo.ConfigurationGroupMembership', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ConfigurationGroupMembership ADD [MigrationSourceId] VARCHAR(30) DEFAULT NULL END
GO
DELETE FROM dbo.ConfigurationGroupMembership WHERE [MigrationSourceId] IS NOT NULL

-- remove all migrated configuration groups, and all others that aren't database/titanium scheduler/titanium support
IF COL_LENGTH('dbo.ConfigurationGroup', 'MigrationSourceId') IS NULL BEGIN ALTER TABLE dbo.ConfigurationGroup ADD [MigrationSourceId] VARCHAR(15) DEFAULT NULL END
GO
DELETE FROM dbo.ConfigurationGroup WHERE [MigrationSourceId] IS NOT NULL

-- don't create configuration groups if we have copied them from the go-live data
IF (SELECT COUNT(1) FROM dbo.ConfigurationGroup) <= 6
BEGIN
	-- change the weightings of existing configuration groups
	UPDATE dbo.ConfigurationGroup SET [ConfigGroupValue] = 998 WHERE [ConfigGroupName] = 'TitaniumScheduler'
	UPDATE dbo.ConfigurationGroup SET [ConfigGroupValue] = 999 WHERE [ConfigGroupName] = 'TitaniumSupport'
	UPDATE dbo.ConfigurationGroup SET [ConfigGroupValue] = 0 WHERE [ConfigGroupName] = 'Database'

	INSERT INTO dbo.ConfigurationGroup ([ConfigGroupName], [ConfigGroupValue], [ConfigGroupColour], 
			[MembershipMethod], [MigrationSourceId])
		SELECT DISTINCT [PROFILEID], 1 /* renumbered later */, '#d6d6d6' /* grey */, 
			0 /* eConfigurationGroupMembershipMethod.Manual */, [PROFILEID]
		FROM dbo.DHSSYS_USERPROFILES

	-- renumber the weighting for configuration groups so that they are unique and in alphabetical order
	;WITH RenumberedGroups AS (
		SELECT [Id], ROW_NUMBER() OVER (ORDER BY [ConfigGroupValue] ASC, [ConfigGroupName] ASC) AS [OrderedValue]
			FROM dbo.ConfigurationGroup
			WHERE [ConfigGroupName] <> 'Database')	-- the configuration group Database always has weighting of zero
		UPDATE tConfigurationGroup
			SET tConfigurationGroup.[ConfigGroupValue] = r.[OrderedValue]
			FROM dbo.ConfigurationGroup AS tConfigurationGroup
			INNER JOIN RenumberedGroups r ON tConfigurationGroup.[Id] = r.[Id]
END
