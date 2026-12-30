#requires -Version 7.0
param(
    [Parameter(Position=0)]$Target,
    [Parameter(ValueFromRemainingArguments)][object[]]$More,
    [switch]$RefreshReadme, [Alias('h')][switch]$Help
)
if ($Help) { Write-Host 'check.ps1 [targets separated by spaces]  Validate without packaging. Add -RefreshReadme to update Published links. Default is native. Examples: x64 arm64, Windows, Linux-x64, all.'; return }
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
. "$PSScriptRoot/helpers/buildHelper.ps1"

function checkApp {
    param($architectures)
    runNativeCommand cargo @('fmt', '--check', '--manifest-path', 'src-tauri/Cargo.toml') 'Formatting check'
    installPackages
    runNativeCommand npm @('run', 'build') 'Page build'
    foreach ($arch in expandArchitectures $architectures) {
        runNativeCommand cargo @('clippy', '--target', (getRustTarget $arch), '--locked', '--all-targets', '--manifest-path', 'src-tauri/Cargo.toml', '--', '-D', 'warnings') 'Clippy'
    }
    runNativeCommand cargo @('test', '--locked', '--manifest-path', 'src-tauri/Cargo.toml') 'Tests'
    Write-Host 'Cargo tests ran on the build host.'
}

$selected = @(selectTargets $PSBoundParameters)
assertBuildTools $selected
assertVersion
$local = @(localArchitectures $selected)
if ($local.Count) {
    checkApp $local
    Write-Host "Page build, Rust formatting and Clippy passed for $($local -join ', ')."
}
invokeRemoteTargets $selected check
checkDownloadLinks -Refresh:$RefreshReadme
Write-Host "$projectName $versionContents checks complete."
closeOut
