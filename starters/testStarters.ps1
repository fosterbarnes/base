#requires -Version 7.0
# Makes a project from every starter, runs its checks and builds its downloads.
# Run it after changing a starter or a shared script. It isn't part of a push or release, because it takes a while.
param([ValidateSet('wpf', 'cpp', 'rust', 'tauri')][string[]]$Starter = @('wpf', 'cpp', 'rust', 'tauri'), [string]$Folder, [switch]$FoundationOnly, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
testStarters.ps1 [-Starter wpf,cpp,rust,tauri] [-Folder <path>] [-FoundationOnly]: builds the starters as new projects would.
Use -FoundationOnly for layout, mode, version, target and package checks without compilers.
They are built in a temporary folder that is deleted, or in -Folder, which keeps them.
'@
    return
}
$ErrorActionPreference = 'Stop'
# Simulate host architectures without invoking a compiler or remote machine.
function testTargets {
    function expectFailure($Action, $Pattern) {
        try { & $Action | Out-Null } catch {
            if ($_.Exception.Message -notlike $Pattern) { throw }
            return
        }
        throw "Expected failure matching $Pattern"
    }
    . "$Folder/scripts/helpers/buildHelper.ps1"
    $packages = @{ Windows='installer','zip'; macOS='dmg','zip'; Linux='tar.gz' }
    $supportedTargets = $null
    $targets = @{ Windows='x64','arm64'; macOS='universal','arm64'; Linux='x64' }
    $configuredTargets = @(getConfiguredTargets)
    if ((resolveTargets @() macOS arm64) -cne 'macOS-arm64') { throw 'Native preference failed' }
    if ((resolveTargets @() macOS x64) -cne 'macOS-universal') { throw 'Universal fallback failed' }
    if ((resolveTargets @() Linux arm64) -cne 'Linux-x64') { throw 'Single target fallback failed' }
    if ((resolveTargets @('X64','windows','Linux-x64') Windows arm64) -join ' ' -cne 'Windows-x64 Windows-arm64 Linux-x64') { throw 'Selection or deduplication failed' }
    if (@(resolveTargets all).Count -ne 5) { throw 'Incomplete selection' }
    if (@(getDownloads).Count -ne 9) { throw 'Incorrect package count' }
    expectFailure { resolveTargets @() Windows x86 } 'No default*'
    expectFailure { resolveTargets 'x64,arm64' } 'Separate targets*'
    expectFailure { resolveTargets @('Windows','Linux-x86') } 'Unknown or unconfigured*'
    expectFailure { assertBuildTools $configuredTargets } 'No builder*'
    $targets = @{ Windows='x64','X64' }
    expectFailure { getConfiguredTargets } 'Repeated target*'
    $targets = @{ Linux='universal' }
    expectFailure { getConfiguredTargets } 'Invalid target*'
}

# Check actual PE machine types inside the portable archives, without launching foreign architectures.
function testWindowsPackages($Folder) {
    $app = Split-Path -Leaf $Folder
    $programs = @("$app.exe")
    foreach ($arch in 'x64','arm64') {
        $base = "$Folder/publish/$($app)_v0.1.0_windows-$arch"
        if (!(Get-Item -LiteralPath "$($base)_installer.exe").Length) { throw "Missing installer for $arch" }
        $zip = [IO.Compression.ZipFile]::OpenRead("$($base)_portable.zip")
        try {
            foreach ($program in $programs) {
                $entry = $zip.GetEntry($program)
                if (!$entry) { throw "Missing $program in $($base)_portable.zip" }
                $reader = [IO.BinaryReader]::new($entry.Open())
                try {
                    [void]$reader.ReadBytes(60)
                    $offset = $reader.ReadInt32()
                    [void]$reader.ReadBytes($offset - 64)
                    $machine = $arch -eq 'x64' ? 0x8664 : 0xaa64
                    if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne $machine) {
                        throw "$program in $($base)_portable.zip is not a $arch executable."
                    }
                } finally { $reader.Dispose() }
            }
        } finally { $zip.Dispose() }
        Write-Host "Verified $app $arch installer presence and portable executables"
    }
}

# Exercise promotion and rollback in a private subdirectory of the generated project.
function testPackaging($Folder) {
    . "$Folder/scripts/helpers/packageHelper.ps1"
    $publishFolder = "$Folder/publish/test-$([guid]::NewGuid())"
    $stage = "$publishFolder/stage"
    $packages = @{ Windows='installer','exe'; macOS='dmg','zip'; Linux='tar.gz' }
    $targets = @{ Windows='x64'; macOS='universal'; Linux='arm64' }
    $configuredTargets = 'Windows-x64','macOS-universal','Linux-arm64'
    $files = @(getDownloads)
    $prefix = "$($projectName)_v0.1.0"
    $expected = @("$($prefix)_windows-x64_installer.exe", "$($prefix)_windows-x64_portable.exe",
        "$($prefix)_macos-universal.dmg", "$($prefix)_macos-universal.app.zip", "$($prefix)_linux-arm64.tar.gz")
    if (Compare-Object $expected $files.File -CaseSensitive) { throw 'Incorrect filenames' }
    $readme = "$Folder/README.md"
    $downloads = $files
    $tag = 'v0.1.0'
    $titles = [regex]::Matches((getReadme), '<th>(.*?)</th>') | ForEach-Object { $_.Groups[1].Value }
    if (($titles -join '|') -cne 'Windows x64|macOS Universal (Intel and Apple Silicon)|Linux arm64') { throw "Incorrect download headings: $titles" }
    $configuredTargets = @('Windows-x64')
    $downloads = @(getDownloads)
    if ((getReadme) -match '<th>') { throw 'A single target needs no headings' }
    $pair = $files[0..1]
    $old = "$publishFolder/$($projectName)_v0.0.9_windows-x64_portable.zip"
    $other = "$publishFolder/$($prefix)_windows-arm64_installer.exe"
    $first = $pair[0].File
    $second = $pair[1].File
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    try {
        foreach ($path in $old,$other,"$publishFolder/keep.txt","$publishFolder/$first") { Set-Content -LiteralPath $path original }
        Set-Content -LiteralPath "$stage/$first" new
        try { installPackagesFromStage $stage $pair; throw 'Accepted missing portable' } catch [Management.Automation.ItemNotFoundException] {}
        if ((Get-Content -LiteralPath "$publishFolder/$first") -ne 'original') { throw 'Premature replacement' }

        # A directory blocks the second move after the first one succeeded.
        Set-Content -LiteralPath "$stage/$second" new
        New-Item -ItemType Directory -Path "$publishFolder/$second" | Out-Null
        try { installPackagesFromStage $stage $pair; throw 'Expected move failure' } catch [IO.IOException] {} catch [UnauthorizedAccessException] {}
        foreach ($path in $old,"$publishFolder/$first") {
            if ((Get-Content -LiteralPath $path) -ne 'original') { throw 'Rollback failed' }
        }
        Remove-Item -LiteralPath "$publishFolder/$second","$stage/previous"
        installPackagesFromStage $stage $pair
        if (Test-Path -LiteralPath $old) { throw 'Stale package left behind' }
        foreach ($path in $other,"$publishFolder/keep.txt") {
            if ((Get-Content -LiteralPath $path) -ne 'original') { throw 'Unrelated file changed' }
        }
        foreach ($file in $pair.File) {
            if ((Get-Content -LiteralPath "$publishFolder/$file") -ne 'new') { throw 'Package missing' }
        }
    } finally { deleteDir $publishFolder }
}

# Run in a separate scope and leave the project at its initial version.
function testFoundation([string]$Folder) {
    Push-Location
    try {
        foreach ($file in '.gitattributes','AGENTS.md','VERSION','scripts/helpers/buildHelper.ps1','scripts/helpers/releaseHelper.ps1','scripts/run.ps1','scripts/bump.ps1','scripts/config.ps1',
                'scripts/check.ps1','scripts/build.ps1','scripts/pack.ps1',
                'scripts/pushRelease.ps1','installer/installer.iss','res/icon/icon.ico') {
            if (!(Test-Path -LiteralPath "$Folder/$file" -PathType Leaf)) { throw "Missing $file" }
        }
        . "$Folder/scripts/helpers/scriptHelper.ps1"
        if ($repoRoot -ne [IO.Path]::GetFullPath($Folder) -or [IO.Path]::GetFullPath($stateFile) -ne [IO.Path]::GetFullPath("$Folder/scripts/releaseState.json")) { throw 'Helper resolved the wrong project' }
        if (Get-ChildItem "$Folder/scripts/*Helper.ps1") { throw 'Unexpected top-level helper' }
        if ((Get-Content "$Folder/AGENTS.md" -Raw) -match '{{') { throw 'Unresolved agent guide' }
        if ($projectType -ne 'Versioned' -or $versionContents -ne '0.1.0') { throw 'Incorrect project defaults' }
        if ([guid]$appId -eq [guid]::Empty) { throw 'Missing installer identity' }
        assertVersion
        testTargets
        testPackaging $Folder
        $config = "$Folder/scripts/config.ps1"
        $original = [IO.File]::ReadAllText($config)
        try {
            [IO.File]::WriteAllText($config, $original.Replace("'Versioned'", "'Publshed'"))
            try {
                . "$Folder/scripts/helpers/scriptHelper.ps1"
                throw 'Accepted a misspelled project type'
            } catch {
                if ($_.Exception.Message -notlike 'Invalid project type*') { throw }
            }
            [IO.File]::WriteAllText($config, $original.Replace("'Versioned'", "'Published'"))
            . "$Folder/scripts/helpers/scriptHelper.ps1"
            if ($projectType -ne 'Published') { throw 'Project type switch failed' }
        } finally {
            [IO.File]::WriteAllText($config, $original)
        }
        & "$Folder/scripts/bump.ps1" minor
        . "$Folder/scripts/helpers/scriptHelper.ps1"
        if ($versionContents -ne '0.2.0') { throw 'Minor bump failed' }
        assertVersion
        [IO.File]::WriteAllText($version, "0.1.0`n")
        . "$Folder/scripts/helpers/scriptHelper.ps1"
        syncVersion
        assertVersion
        $stamp = (Get-Item -LiteralPath $version).LastWriteTimeUtc
        syncVersion
        if ($stamp -ne (Get-Item -LiteralPath $version).LastWriteTimeUtc) { throw 'Unnecessary VERSION rewrite' }
    } finally { Pop-Location }
}

$root = $Folder ? (New-Item -ItemType Directory -Path $Folder -Force).FullName : (Join-Path ([IO.Path]::GetTempPath()) "starters-$([guid]::NewGuid())")
try {
    foreach ($name in $Starter) {
        Write-Host "=== $name starter ==="
        & "$PSScriptRoot/newProject.ps1" $name "$root/my-$name-app"
        testFoundation "$root/my-$name-app"
        if ($FoundationOnly) { continue }
        if (!$IsWindows -and $name -in 'wpf','cpp') { Write-Host "Skipping Windows-only $name build"; continue }
        foreach ($step in 'check','pack') {
            pwsh -NoProfile -NonInteractive -File "$root/my-$name-app/scripts/$step.ps1" all
            if ($LASTEXITCODE) { throw "The $name starter failed at $step." }
        }
        if ($IsWindows) { testWindowsPackages "$root/my-$name-app" }
    }
    Write-Host 'All starters passed.' -ForegroundColor Green
} finally {
    if (-not $Folder -and (Test-Path -LiteralPath $root)) {
        $resolved = (Resolve-Path -LiteralPath $root).ProviderPath
        if ($resolved -ne [IO.Path]::GetFullPath($root) -or (Split-Path $resolved -Leaf) -notmatch '^starters-[0-9a-f-]{36}$') { throw 'Unexpected test folder' }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
