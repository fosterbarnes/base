#requires -Version 7.0
param([switch]$ChecksOnly, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
prePush.ps1               Checks, README download buttons, then installers and ZIPs in an emptied publish\
prePush.ps1 -ChecksOnly   Only the checks and the README. pushRelease.ps1 builds the downloads itself.
'@
    return
}
. "$PSScriptRoot/scriptHelper.ps1"
trap { closeOut $_; break }
assertVersion

# What has to pass before a release.
& "$PSScriptRoot/testScripts.ps1"
runNativeCommand cargo @('fmt', '--check') 'Formatting check'
runNativeCommand cargo @('clippy', '--locked', '--all-targets', '--', '-D', 'warnings') 'Clippy'
runNativeCommand cargo @('test', '--locked') 'Tests'

updateReadme
if (-not $ChecksOnly) {
    deleteDir $publishFolder
    & "$PSScriptRoot/buildInstaller.ps1"
}
Write-Host "$projectName $versionContents passed$($ChecksOnly ? '' : ' and is in publish\'). Nothing was committed or pushed."
closeOut
