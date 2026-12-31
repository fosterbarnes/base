#requires -Version 7.0
# Makes a new project from each starter, checks it and builds its downloads.
param([ValidateSet('wpf', 'slint', 'tauri')][string[]]$Starter = @('wpf', 'slint', 'tauri'), [Alias('h')][switch]$Help)
if ($Help) { Write-Host 'testStarters.ps1 [wpf|slint|tauri]: makes a throwaway project from each starter, or only the one you name, and builds it.'; return }
$ErrorActionPreference = 'Stop'

# These have the same scripts. Only config.ps1 is their own.
foreach ($file in Get-ChildItem -LiteralPath "$PSScriptRoot/wpf/scripts" -Recurse -File | Where-Object Name -ne 'config.ps1') {
    foreach ($other in 'slint', 'tauri') {
        $copy = $file.FullName.Replace((Join-Path $PSScriptRoot 'wpf'), (Join-Path $PSScriptRoot $other))
        if ((Get-FileHash -LiteralPath $file).Hash -ne (Get-FileHash -LiteralPath $copy).Hash) { throw "$($file.Name) differs between the wpf and $other starters." }
    }
}

$root = Join-Path ([IO.Path]::GetTempPath()) "starters-$([guid]::NewGuid())"
try {
    foreach ($name in $Starter) {
        Write-Host "=== $name starter ==="
        $app = "$root/my-$name-app"
        & "$PSScriptRoot/newProject.ps1" $name $app
        foreach ($file in Get-ChildItem -LiteralPath $app -Recurse -File -Force) {
            $path = [IO.Path]::GetRelativePath($app, $file.FullName)
            if ($path -match 'starter' -or ($file.Extension -notin '.png', '.ico' -and [IO.File]::ReadAllText($file.FullName) -match '\bstarter\b|0{8}-0{4}')) {
                throw "$path still has the starter's name or installer ID."
            }
        }
        & "$PSScriptRoot/testScripts.ps1" $app
        pwsh -NoProfile -NonInteractive -File "$app/scripts/prePush.ps1"
        if ($LASTEXITCODE) { throw "The $name starter failed." }
        if (@(Get-ChildItem "$app/publish/*v0.1.0*").Count -ne 4) { throw "The $name starter didn't make an installer and a zip for x64 and arm64." }
    }
    Write-Host 'All starters passed.' -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
