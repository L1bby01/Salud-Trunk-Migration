$buildNumber = ""
$commonVersionInfo = ".\..\..\..\..\..\Shared\CommonVersionInfo.cs"

Get-Content $commonVersionInfo | Foreach-Object {
    if ($_.Contains("AssemblyFileVersion(")) {
        $var = $_.Split('"')
        if ($var.Length -eq 3) {
            $buildNumber = $var[1]
        }
    }
}
if ($buildNumber -eq "") {
    Write-Error "Could not find AssemblyFileVersion in CommonVersionInfo.cs ($commonVersionInfo)"
    "Could not find AssemblyFileVersion in CommonVersionInfo.cs ($commonVersionInfo)"
    return;
}

# replace [BUILDVERSION], create contents.xml
(Get-Content contents_source.xml) -replace '\[BUILDVERSION\]', $buildNumber | Set-Content Contents.xml

Compress-Archive -DestinationPath "DataMigration.zip" -Path "Contents.xml", "*.sql", "*.json" -Force