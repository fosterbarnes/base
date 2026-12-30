#requires -Version 7.0
# Starts a WPF, Rust, C++ or Tauri project from a starter and the shared parts of base.
param([Parameter(Position = 0)][ValidateSet('rust', 'cpp', 'tauri', 'wpf')][string]$Starter, [Parameter(Position = 1)][string]$Folder, [Alias('h')][switch]$Help)
if ($Help -or -not $Starter -or -not $Folder) {
    Write-Host @'
newProject.ps1 <wpf|rust|cpp|tauri> <folder>: makes a project in a new folder, named after that folder.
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

# Copy only named inputs. Build outputs, local files and release state never enter a project.
$Starter = $Starter.ToLowerInvariant()
New-Item -ItemType Directory -Path "$Folder/scripts/helpers" -Force | Out-Null
foreach ($script in 'agentPush', 'push', 'bump', 'helpers/scriptHelper') {
    Copy-Item -LiteralPath "$base/scripts/$script.ps1" -Destination "$Folder/scripts/$script.ps1"
}
Copy-Item -LiteralPath "$base/LICENSE", "$base/.gitattributes" -Destination $Folder
$common = @(
    'installer/installer.iss'
    'res/icon/icon.ico'
    'res/icon/icon.png'
    'res/icon/icon128.png'
    'res/icon/icon256.png'
    'res/icon/icon32.png'
    'res/icon/icon512.png'
    'res/icon/icon64.png'
    'res/icon/installer-wizard-large.png'
    'res/icon/installer-wizard-small.png'
    'scripts/helpers/packageHelper.ps1'
    'scripts/pack.ps1'
    'scripts/pushRelease.ps1'
    'scripts/helpers/releaseHelper.ps1'
    'scripts/testScripts.ps1'
)
foreach ($file in $common) {
    $target = Join-Path $Folder $file
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    Copy-Item -LiteralPath "$PSScriptRoot/common/$file" -Destination $target
}
$inputs = switch ($Starter) {
    'cpp' {
        '.gitignore'
        'scripts/config.ps1'
        'scripts/build.ps1'
        'scripts/helpers/buildHelper.ps1'
        'scripts/check.ps1'
        'scripts/run.ps1'
        'src/app.manifest'
        'src/app.rc'
        'src/main.cpp'
        'src/settings.cpp'
        'src/settings.h'
        'src/starter.vcxproj'
        'src/theme.h'
        'src/update.cpp'
        'src/update.h'
        'starter.slnx'
    }
    'rust' {
        '.gitignore'
        'build.rs'
        'Cargo.lock'
        'Cargo.toml'
        'resources.rc'
        'scripts/config.ps1'
        'scripts/build.ps1'
        'scripts/helpers/buildHelper.ps1'
        'scripts/check.ps1'
        'scripts/run.ps1'
        'src/main.rs'
        'ui/main.slint'
        'ui/theme.slint'
        'ui/widgets.slint'
    }
    'tauri' {
        '.gitignore'
        'index.html'
        'installer/project.iss'
        'scripts/helpers/webView.ps1'
        'package-lock.json'
        'package.json'
        'scripts/config.ps1'
        'scripts/build.ps1'
        'scripts/helpers/buildHelper.ps1'
        'scripts/check.ps1'
        'scripts/run.ps1'
        'src/main.css'
        'src/main.ts'
        'src-tauri/build.rs'
        'src-tauri/capabilities/main.json'
        'src-tauri/Cargo.lock'
        'src-tauri/Cargo.toml'
        'src-tauri/src/main.rs'
        'src-tauri/tauri.conf.json'
        'tsconfig.json'
        'vite.config.ts'
    }
    'wpf' {
        '.gitignore'
        'scripts/config.ps1'
        'scripts/build.ps1'
        'scripts/helpers/buildHelper.ps1'
        'scripts/check.ps1'
        'scripts/run.ps1'
        'src/Directory.Build.props'
        'src/starter/App.xaml'
        'src/starter/App.xaml.cs'
        'src/starter/helpers/AppSettings.cs'
        'src/starter/helpers/UpdateCheck.cs'
        'src/starter/helpers/WindowsTitleBarTheme.cs'
        'src/starter/starter.csproj'
        'src/starter/theme/colors.xaml'
        'src/starter/theme/controls.xaml'
        'src/starter/theme/spacing.xaml'
        'src/starter/windows/MainWindow.xaml'
        'src/starter/windows/MainWindow.xaml.cs'
        'starter.sln'
    }
}
# Save the creation platform in config so a checkout on another OS has the same release targets.
$platformDefaults, $packageDefaults = if ($Starter -in 'rust','tauri' -and $IsMacOS) {
    "macOS = 'universal', 'arm64'", "macOS = 'dmg', 'zip'"
} elseif ($Starter -in 'rust','tauri' -and $IsLinux) {
    "Linux = 'x64'", "Linux = 'tar.gz'"
} else { "Windows = 'x64', 'arm64'", "Windows = 'installer', 'zip'" }
$appId = (New-Guid).ToString().ToUpperInvariant()
foreach ($file in $inputs) {
    $target = Join-Path $Folder ($file.Replace('starter', $name))
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    $text = [IO.File]::ReadAllText("$PSScriptRoot/$Starter/$file") -creplace '\bstarter(?=Updater\b|\b)', $name
    if ($file -eq 'scripts/helpers/buildHelper.ps1') {
        $text = $text.TrimEnd() + "`n`n" + [IO.File]::ReadAllText("$PSScriptRoot/common/buildSupport.ps1")
    }
    if ($file -eq 'scripts/config.ps1') {
        $text = $text.Replace('@{} # targets', "@{ $platformDefaults }").Replace('@{} # packages', "@{ $packageDefaults }")
    }
    [IO.File]::WriteAllText($target, $text.Replace('00000000-0000-0000-0000-000000000000', $appId))
}
# The Rust and Tauri apps share these.
$rustFolder = @{ rust = 'src'; tauri = 'src-tauri/src' }[$Starter]
if ($rustFolder) {
    foreach ($file in 'settings.rs', 'update.rs') {
        $text = [IO.File]::ReadAllText("$PSScriptRoot/common/rust/$file") -creplace '\bstarter\b', $name
        [IO.File]::WriteAllText("$Folder/$rustFolder/$file", $text)
    }
}
[IO.File]::WriteAllText("$Folder/VERSION", "0.1.0`n")
$guide = [IO.File]::ReadAllText("$PSScriptRoot/common/AGENTS.md")
[IO.File]::WriteAllText("$Folder/AGENTS.md", $guide.Replace('{{projectName}}', $name).Replace('{{framework}}', $Starter))
# Leave the download area empty until the app publishes its first release.
$template = [IO.File]::ReadAllText("$base/docs/READMETEMPLATE.md")
$intro = ($template -split '(?m)^## Downloads', 2)[0].TrimEnd()
[IO.File]::WriteAllText("$Folder/README.md", $intro.Replace('{{projectName}}', $name) + "`n`n<!-- Quick Reference -->`n<!-- End Quick Reference -->`n")
Write-Host "Made $Folder. See docs/IMPORT.md in base for next steps."
