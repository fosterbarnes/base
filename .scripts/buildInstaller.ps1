#requires -Version 7.0
# The same in every project that ships an installer and a ZIP for Windows.
param([switch]$x64, [switch]$arm64, [Alias('h')][switch]$Help)
if ($Help) { Write-Host 'buildInstaller.ps1 [-x64] [-arm64]: runs build.ps1, then makes the installers and portable ZIPs in publish\'; return }
. "$PSScriptRoot/scriptHelper.ps1"
trap { closeOut $_; break }
$iscc = getInnoSetup
if (-not (Test-Path -LiteralPath "$iconFolder/installer-wizard-large.png")) { makeIcons }
& "$PSScriptRoot/build.ps1" -x64:$x64 -arm64:$arm64

foreach ($architecture in getArchitectures -x64:$x64 -arm64:$arm64) {
    $folder = "$buildFolder/$architecture"
    $name = getDownloadName $architecture
    if (-not (Test-Path -LiteralPath "$folder/$exeName")) { throw "build.ps1 did not make $folder/$exeName." }
    assertNoHomePath $folder
    Write-Host "=== packaging $architecture ==="
    runNativeCommand $iscc @(
        '/Q', "/DAppName=$projectName", "/DAppExeName=$exeName", "/DAppId=$appId", "/DAppVersion=$versionContents", "/DAppPublisher=$appPublisher"
        "/DAppURL=$appURL", "/DArch=$architecture", "/DOutputName=$name", "$repoRoot/.installer/installer.iss"
    ) "$architecture installer"
    Compress-Archive -Path "$folder/*" -DestinationPath "$publishFolder/$name.zip" -Force
    Write-Host "Made publish\$name.exe and publish\$name.zip"
}
closeOut
