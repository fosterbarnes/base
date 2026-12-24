#requires -Version 7.0
# Starts a Rust, C++ or Tauri project from a starter and the shared parts of base.
param([Parameter(Position = 0)][ValidateSet('rust', 'cpp', 'tauri')][string]$Starter, [Parameter(Position = 1)][string]$Folder, [Alias('h')][switch]$Help)
if ($Help -or -not $Starter -or -not $Folder) {
    Write-Host @'
newProject.ps1 <rust|cpp|tauri> <folder>: makes a project in a new folder, named after that folder.
It gets the starter's app, the shared scripts, the installer, the icons and a README to fill in.
'@
    return
}
$ErrorActionPreference = 'Stop'
$base = Split-Path $PSScriptRoot
$Folder = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Folder)
$name = Split-Path -Leaf $Folder
if ($name -notmatch '^[a-z][a-z0-9]*(-[a-z0-9]+)*$') { throw "The folder name is also the app's name, so it can only have letters, numbers and single dashes: $name" }
if (Test-Path -LiteralPath $Folder) { throw "$Folder already exists." }

New-Item -ItemType Directory -Path $Folder -Force | Out-Null
foreach ($item in '.scripts', '.installer', '.version', '.res') { New-Item -ItemType Directory -Path "$Folder/$item" | Out-Null }
foreach ($script in 'agentPush', 'push', 'pushRelease', 'releaseHelper', 'newVersion', 'buildInstaller', 'scriptHelper', 'testScripts') {
    Copy-Item -LiteralPath "$base/.scripts/$script.ps1" -Destination "$Folder/.scripts"
}
Copy-Item -LiteralPath "$base/.installer/installer.iss" -Destination "$Folder/.installer"
Copy-Item -LiteralPath "$base/.res/icon" -Destination "$Folder/.res" -Recurse
Copy-Item -LiteralPath "$base/LICENSE" -Destination $Folder
Copy-Item -LiteralPath "$base/src/.md/READMETEMPLATE.md" -Destination "$Folder/README.md"
# Only what Git has, so a build made inside the starter stays behind.
foreach ($file in git -C "$PSScriptRoot/$Starter" ls-files --cached --others --exclude-standard) {
    $target = "$Folder/$($file.Replace('starter', $name))"
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    $text = [IO.File]::ReadAllText("$PSScriptRoot/$Starter/$file") -creplace '\bstarter\b', $name
    [IO.File]::WriteAllText($target, $text.Replace('00000000-0000-0000-0000-000000000000', "$(New-Guid)".ToUpperInvariant()))
}
[IO.File]::WriteAllText("$Folder/.version/version", "0.1.0`n")
[IO.File]::WriteAllText("$Folder/README.md", [IO.File]::ReadAllText("$Folder/README.md").Replace('{{projectName}}', $name).Replace('{{version}}', '0.1.0'))
Write-Host "Made $Folder. src/.md/IMPORT.md in base says what to do next."
