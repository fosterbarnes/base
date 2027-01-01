#requires -Version 7.0
# Makes a new project from a starter: a copy with a new name.
param([Parameter(Position = 0)][ValidateSet('wpf', 'slint', 'egui', 'tauri')][string]$Starter, [Parameter(Position = 1)][string]$Folder, [Alias('h')][switch]$Help)
if ($Help -or -not $Starter -or -not $Folder) {
    Write-Host @'
newProject.ps1 <wpf|slint|egui|tauri> <folder>: makes a project in a new or empty folder, or a repo you just cloned, named after that folder.
It gets the starter's app, scripts, installer and icons, and a README to fill in.
'@
    return
}
$ErrorActionPreference = 'Stop'
$Folder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder)
$name = Split-Path -Leaf $Folder
if ($name -notmatch '^[a-z][a-z0-9]*(-[a-z0-9]+)*$') { throw "The folder name is also the app's name, so it can only have letters, numbers and single dashes: $name" }
if (Test-Path -LiteralPath $Folder -PathType Leaf) { throw "$Folder is a file, not a folder." }
# A repo fresh from GitHub is fine too. It can come with these files, and only the license is kept.
$existing = @((Get-ChildItem -LiteralPath $Folder -Force -ErrorAction Ignore).Name)
if ($existing -contains '.git') {
    $existing = $existing | Where-Object { $_ -notin '.git', 'README.md', 'LICENSE', '.gitignore', '.gitattributes' }
    if (git -C $Folder status --porcelain) { throw "$Folder has changes that aren't committed." }
}
if ($existing) { throw "$Folder isn't empty." }
$keepLicense = Test-Path -LiteralPath "$Folder/LICENSE"

# Copy the starter without anything Git ignores, and give it a name and installer ID of its own.
$files = git -C "$PSScriptRoot/$Starter" ls-files --cached --others --exclude-standard
if ($LASTEXITCODE -or !$files) { throw 'Could not list the starter files. This needs Git, and base as a Git checkout.' }
$codeName = -join ($name -split '-' | ForEach-Object { $_.Substring(0, 1).ToUpperInvariant() + $_.Substring(1) })
foreach ($file in $files) {
    $source = "$PSScriptRoot/$Starter/$file"
    if (!(Test-Path -LiteralPath $source) -or ($keepLicense -and $file -eq 'LICENSE')) { continue }
    $target = "$Folder/$($file.Replace('starter', $name))"
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    if ($file -match '\.(png|ico)$') { Copy-Item -LiteralPath $source -Destination $target; continue }
    $text = [IO.File]::ReadAllText($source) -creplace '[Ss]tarter', { $_.Value -ceq 'Starter' ? $codeName : $name }
    [IO.File]::WriteAllText($target, $text.Replace('00000000-0000-0000-0000-000000000000', (New-Guid).ToString().ToUpperInvariant()))
}
# Git ignores this one, but it is about this PC, so a new project can use it too.
if (Test-Path -LiteralPath "$PSScriptRoot/$Starter/scripts/core/machines.ps1") { Copy-Item -LiteralPath "$PSScriptRoot/$Starter/scripts/core/machines.ps1" -Destination "$Folder/scripts/core" }
Write-Host "Made $Folder. Start it with scripts/_run.ps1."
