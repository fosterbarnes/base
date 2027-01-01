#requires -Version 7.0
# Makes a new project from each starter, checks it and builds its downloads.
param([ValidateSet('wpf', 'slint', 'egui', 'tauri')][string[]]$Starter = @('wpf', 'slint', 'egui', 'tauri'), [Alias('h')][switch]$Help)
if ($Help) { Write-Host 'testStarters.ps1 [wpf|slint|egui|tauri]: makes a throwaway project from each starter, or only the one you name, and builds it. egui also needs the Mac and Linux computers.'; return }
$ErrorActionPreference = 'Stop'

# These have the same scripts. Only config.ps1 is their own.
foreach ($file in Get-ChildItem -LiteralPath "$PSScriptRoot/wpf/scripts" -Recurse -File | Where-Object Name -ne 'config.ps1') {
    foreach ($other in 'slint', 'egui', 'tauri') {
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
        # Builds on other computers only send what Git knows about.
        git init -q -b main $app
        pwsh -NoProfile -NonInteractive -File "$app/scripts/prePush.ps1"
        if ($LASTEXITCODE) { throw "The $name starter failed." }
        $expected = $name -eq 'egui' ? 7 : 4
        if (@(Get-ChildItem "$app/publish/*v0.1.0*").Count -ne $expected) { throw "The $name starter didn't make all $expected downloads." }
    }
    Write-Host 'All starters passed.' -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
