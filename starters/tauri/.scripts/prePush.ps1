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
runNativeCommand cargo @('fmt', '--check', '--manifest-path', 'src-tauri/Cargo.toml') 'Formatting check'
installPackages
runNativeCommand npm @('run', 'build') 'Page build'
runNativeCommand cargo @('clippy', '--locked', '--all-targets', '--manifest-path', 'src-tauri/Cargo.toml', '--', '-D', 'warnings') 'Clippy'

updateReadme
if (-not $ChecksOnly) {
    deleteDir $publishFolder
    & "$PSScriptRoot/buildInstaller.ps1"
}
Write-Host "$projectName $versionContents passed$($ChecksOnly ? '' : ' and is in publish\'). Nothing was committed or pushed."
closeOut
