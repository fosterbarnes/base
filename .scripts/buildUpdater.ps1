#requires -Version 7.0
param([switch]$x64, [switch]$arm64, [Alias('h')][switch]$Help)
if ($Help) { Write-Host 'buildUpdater.ps1 [-x64] [-arm64]: adds the updater to the builds in publish\build\'; return }
. "$PSScriptRoot/scriptHelper.ps1"
trap { closeOut $_; break }
foreach ($architecture in getArchitectures -x64:$x64 -arm64:$arm64) {
    if (-not (Test-Path -LiteralPath "$buildFolder/$architecture/$exeName")) { throw "Run build.ps1 -$architecture first." }
    Write-Host "=== building $projectName updater $architecture ==="
    publishProject $updaterCsproj $architecture
}
closeOut
