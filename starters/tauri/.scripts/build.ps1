#requires -Version 7.0
param([switch]$x64, [switch]$arm64, [Alias('h')][switch]$Help)
if ($Help) { Write-Host 'build.ps1 [-x64] [-arm64]: release builds, in publish\build\'; return }
. "$PSScriptRoot/scriptHelper.ps1"
trap { closeOut $_; break }
getWebView2Setup
foreach ($architecture in getArchitectures -x64:$x64 -arm64:$arm64) {
    Write-Host "=== building $projectName $versionContents $architecture ==="
    $app = buildApp Release $architecture
    deleteDir "$buildFolder/$architecture"
    New-Item -ItemType Directory -Path "$buildFolder/$architecture" | Out-Null
    Copy-Item -LiteralPath $app -Destination "$buildFolder/$architecture/$exeName"
}
closeOut
