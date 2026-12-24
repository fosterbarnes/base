#requires -Version 7.0
param([switch]$x64, [switch]$arm64, [Alias('h')][switch]$Help)
if ($Help) { Write-Host 'build.ps1 [-x64] [-arm64]: release builds of the app and its updater, in publish\build\'; return }
. "$PSScriptRoot/scriptHelper.ps1"
trap { closeOut $_; break }
foreach ($architecture in getArchitectures -x64:$x64 -arm64:$arm64) {
    Write-Host "=== building $projectName $versionContents $architecture ==="
    deleteDir "$buildFolder/$architecture"
    publishProject $csproj $architecture
}
& "$PSScriptRoot/buildUpdater.ps1" -x64:$x64 -arm64:$arm64
closeOut
