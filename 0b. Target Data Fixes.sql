DELETE FROM DocumentType
GO


/*
Begin Montreal-specific fixes - should be removed later
*/
DELETE FROM dbo.DENTIST4 WHERE [code] <> 'TitaniumSupport'
DELETE FROM dbo.WINLOGON WHERE [name] NOT LIKE 'Titanium%'
DELETE FROM dbo.UserLogin WHERE [UserID] NOT LIKE 'Titanium%'
DELETE FROM dbo.USERAPPTBK
DELETE FROM Gender
/*
END Montreal-specific fixes
*/

-- the tags and tag assignments have been copied from the target database, and
-- will be copied back at the end of the migration, so delete the locations in
-- the target database now
DELETE FROM dbo.TagAssignment
DELETE FROM dbo.Tag

-- the Payment Methods have been copied from the target database, and will be copied back at the end of the migration, 
-- so delete the Payment methods in the target database now
DELETE FROM dbo.PMETHOD

-- the locations have been copied from the target database, and will be copied
-- back at the end of the migration, so delete the locations in the target
-- database now
ALTER TABLE dbo.PhysicalLocationPhysicalAddressLink
    NOCHECK CONSTRAINT fkTitanium_PhysicalLocationPhysicalAddressLink_EntityId_CLINICPHYSICAL_Id
DELETE FROM dbo.CLINICPHYSICAL
ALTER TABLE dbo.PhysicalLocationPhysicalAddressLink
    WITH NOCHECK CHECK CONSTRAINT fkTitanium_PhysicalLocationPhysicalAddressLink_EntityId_CLINICPHYSICAL_Id

-- there are several record numbers in the target database that have zero for the file number
-- part - see DEV-26319
UPDATE dbo.APPBOOK SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00110:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.ChartPatientFee SET [FeeScheduleItemId] = REPLACE([FeeScheduleItemId], ':00000:', ':00440:') WHERE [FeeScheduleItemId] LIKE '%:00000:%'
UPDATE dbo.FeeScheduleFee SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00440:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.CourseOfTreatment SET [FeeScheduleId] = REPLACE([FeeScheduleId], ':00000:', ':00410:') WHERE [FeeScheduleId] LIKE '%:00000:%'
UPDATE dbo.DATACONFIG SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00410:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.DENTIST4 SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00034:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.FeeSchedule SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00410:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.RECALL SET [ridRecallType] = REPLACE([ridRecallType], ':00000:', ':00218:') WHERE [ridRecallType] LIKE '%:00000:%'
UPDATE dbo.RecallType SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00218:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.UID SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00105:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.USERAPPTBK SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00190:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.USERPAYOR SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00329:') WHERE [RecordNum] LIKE '%:00000:%'
UPDATE dbo.WINLOGON SET [RecordNum] = REPLACE([RecordNum], ':00000:', ':00005:') WHERE [RecordNum] LIKE '%:00000:%'
GO

-- funding scheme (provider) records also have record numbers in the target database that have
-- zero for the file number part, but we have already copied these to the source database, so 
-- we will fix them in the source database as part of the funding scheme migration. We can delete
-- the funding scheme records in the target database because they will be copied back from the
-- source database at the end of the migration

ALTER TABLE dbo.FundingSchemeRule
	NOCHECK CONSTRAINT fkTitanium_FundingSchemeRule_FundingSchemeId_PROVIDER_RecordNum
UPDATE dbo.ConsentFundingScheme SET [FundingSchemeId] = REPLACE([FundingSchemeId], ':00000:', ':00058:') WHERE [FundingSchemeId] LIKE '%:00000:%'
UPDATE dbo.CourseOfTreatmentTypeFundingScheme SET [FundingSchemeId] = REPLACE([FundingSchemeId], ':00000:', ':00058:') WHERE [FundingSchemeId] LIKE '%:00000:%'
UPDATE dbo.FundingSchemeRule SET [FundingSchemeId] = REPLACE([FundingSchemeId], ':00000:', ':00058:') WHERE [FundingSchemeId] LIKE '%:00000:%'
DELETE FROM PROVIDER
ALTER TABLE dbo.FundingSchemeRule
    WITH NOCHECK CHECK CONSTRAINT fkTitanium_FundingSchemeRule_FundingSchemeId_PROVIDER_RecordNum

-- fix incorrect timezones - see DEV-26373
DECLARE @timezone AS NVARCHAR(100) = (SELECT [Value] FROM dbo.KeyValueStore WHERE [Key] = 'TIMEZONE')
UPDATE dbo.APPBOOK SET [TimeZone] = @timezone WHERE [TimeZone] IS NOT NULL AND LEN([TimeZone]) > 0 AND [TimeZone] <> @timezone
UPDATE dbo.AppointmentRoom SET [TimeZone] = @timezone WHERE [TimeZone] IS NOT NULL AND LEN([TimeZone]) > 0 AND [TimeZone] <> @timezone
UPDATE dbo.CLINIC SET [TimeZone] = @timezone WHERE [TimeZone] IS NOT NULL AND LEN([TimeZone]) > 0 AND [TimeZone] <> @timezone
UPDATE dbo.OperatingTimeZones SET [TimeZone] = @timezone WHERE [TimeZone] IS NOT NULL AND LEN([TimeZone]) > 0 AND [TimeZone] <> @timezone
UPDATE dbo.ScheduledEvent SET [TimeZone] = @timezone WHERE [TimeZone] IS NOT NULL AND LEN([TimeZone]) > 0 AND [TimeZone] <> @timezone
UPDATE dbo.CurrentDateProfile SET [SystemTimezone] = @timezone WHERE [SystemTimezone] IS NOT NULL AND LEN([SystemTimezone]) > 0 AND [SystemTimezone] <> @timezone
GO
