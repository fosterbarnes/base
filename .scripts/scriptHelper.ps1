#requires -Version 7.0
# Loaded by every script, and the same in every project. What is different about a project goes in project.ps1.
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Path $PSScriptRoot -Parent
$readme = "$repoRoot/README.md"
$commitFile = "$repoRoot/commit.md"
$releaseFile = "$repoRoot/release.md"
$stateFile = "$PSScriptRoot/releaseState.json"
$publishFolder = "$repoRoot/publish"
$buildFolder = "$publishFolder/build"
$iconFolder = "$repoRoot/.res/icon"
$version = "$repoRoot/.version/version"
$versionContents = (Test-Path -LiteralPath $version) ? [IO.File]::ReadAllText($version).Trim() : ''
$tag = "v$versionContents"

# project.ps1 can change these.
$architectures = @('x64', 'arm64') # Windows builds. Empty for none.
$versionFiles = @{}                # Other files that hold the version, each with a pattern matching only the number.
$downloads = $null                 # The files in a release. Without it, an installer and a ZIP per architecture.
$buildBeforeCommit = $false        # True builds a release before its commit is made, instead of after.

# --- Files and tools

function runNativeCommand {
    param([Parameter(Mandatory)][string]$FilePath, [Parameter(Mandatory)]$ArgumentList, [Parameter(Mandatory)][string]$Name)
    & $FilePath @ArgumentList
    if ($LASTEXITCODE) { throw "$Name failed (exit $LASTEXITCODE)." }
}

function writeFileNoBom {
    param([Parameter(Mandatory)][string]$LiteralPath, [Parameter(Mandatory)][string]$Content)
    [IO.File]::WriteAllText($LiteralPath, $Content, [Text.UTF8Encoding]::new($false))
}

function deleteDir {
    param([Parameter(Mandatory)][string]$Path)
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Recurse -Force }
}

function openUrl {
    param([Parameter(Mandatory)][string]$Url)
    Start-Process $Url
}

# --- Building

function getHostArchitecture { "$([Runtime.InteropServices.RuntimeInformation]::OSArchitecture)".ToLowerInvariant() }

# Every architecture the project ships, or only the ones asked for.
function getArchitectures {
    param([switch]$x64, [switch]$arm64)
    $wanted = @(if ($x64) { 'x64' }; if ($arm64) { 'arm64' })
    $architectures | Where-Object { -not $wanted -or $_ -in $wanted }
}

# The name of a download without its extension, such as base_v0.1.0_windows-x64.
function getDownloadName {
    param([Parameter(Mandatory)][string]$Architecture)
    "${projectName}_v${versionContents}_windows-$Architecture"
}

function getInnoSetup {
    $iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue)?.Source ?? "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
    if (-not (Test-Path -LiteralPath $iscc)) { throw 'Inno Setup 6 was not found. Get it from https://jrsoftware.org/isdl.php' }
    $iscc
}

# Makes icon.ico, the smaller PNGs and the installer images from icon.png. Needs ImageMagick.
function makeIcons {
    $icon = "$iconFolder/icon.png"
    foreach ($size in 512, 256, 128, 64, 32) {
        runNativeCommand magick @($icon, '-resize', "${size}x$size", "$iconFolder/icon$size.png") "$size px icon"
    }
    runNativeCommand magick @($icon, '-define', 'icon:auto-resize=256,128,64,48,32,16', "$iconFolder/icon.ico") 'icon.ico'
    runNativeCommand magick @($icon, '-resize', '256x256', "$iconFolder/installer-wizard-small.png") 'Small installer image'
    runNativeCommand magick @($icon, '-background', 'black', '-gravity', 'center', '-resize', '240x459', '-extent', '240x459',
        "$iconFolder/installer-wizard-large.png") 'Large installer image'
}

# Stops a release early when something it needs is missing. A project.ps1 with other needs has its own.
function assertBuildTools { getInnoSetup | Out-Null }

# Compilers like to leave the path of the source in the app, and with it the name of the Windows account.
function assertNoHomePath {
    param([Parameter(Mandatory)][string]$Folder)
    foreach ($file in Get-ChildItem -LiteralPath $Folder -Recurse -File -Include '*.exe', '*.dll') {
        $bytes = [IO.File]::ReadAllBytes($file.FullName)
        foreach ($encoding in [Text.Encoding]::Latin1, [Text.Encoding]::Unicode) {
            foreach ($path in $HOME, $HOME.Replace('\', '/')) {
                if ($encoding.GetString($bytes).Contains($path, 'OrdinalIgnoreCase')) { throw "$($file.Name) contains the path of your home folder." }
            }
        }
    }
}

# --- Version and README

# Writes the version to .version/version and everything in $versionFiles, or to nothing if one doesn't match.
function setVersion {
    param([Parameter(Mandatory)][string]$New)
    $updated = @{ $version = "$New`n" }
    foreach ($file in $versionFiles.Keys) {
        $text = [IO.File]::ReadAllText("$repoRoot/$file")
        if ($text -notmatch $versionFiles[$file]) { throw "Could not find the version in $file." }
        $updated["$repoRoot/$file"] = [regex]::Replace($text, $versionFiles[$file], $New)
    }
    foreach ($path in $updated.Keys) { writeFileNoBom -LiteralPath $path -Content $updated[$path] }
}

function assertVersion {
    if ($versionContents -notmatch '^\d+\.\d+\.\d+$') { throw "Not an x.y.z version: '$versionContents'" }
    foreach ($file in $versionFiles.Keys) {
        $found = @([regex]::Matches([IO.File]::ReadAllText("$repoRoot/$file"), $versionFiles[$file]).Value | Select-Object -Unique)
        if ("$found" -cne $versionContents) { throw "$file has version '$found' instead of $versionContents. Change versions with newVersion.ps1." }
    }
}

# An installer and a portable ZIP for every architecture, with the buttons from github.com/fosterbarnes/res.
function getWindowsDownloads {
    foreach ($architecture in $architectures) {
        $name = getDownloadName $architecture
        $button = $architecture -eq 'arm64' ? 'arm64.svg' : "${architecture}Installer.svg"
        @{ File = "$name.exe"; Button = $button; Label = "Windows $architecture installer"; Row = 1 }
        @{ File = "$name.zip"; Button = "${architecture}Portable.svg"; Label = "Windows $architecture portable ZIP"; Row = 2 }
    }
}

# The README with this version's download buttons between its Quick Reference markers.
function getReadme {
    $rows = foreach ($row in $downloads | Group-Object { $_.Row }) {
        '<tr>'
        foreach ($download in $row.Group) {
            $button = "https://raw.githubusercontent.com/fosterbarnes/res/main/btn/$($download.Button)"
            "<td valign=`"top`"><a href=`"$appURL/releases/download/$tag/$($download.File)`"><img src=`"$button`" width=`"180`" height=`"auto`" alt=`"$($download.Label)`"/></a></td>"
        }
        '</tr>'
    }
    $parts = [IO.File]::ReadAllText($readme) -split '(<!-- (?:End )?Quick Reference -->)'
    if ($parts.Count -ne 5) { throw 'The README needs one pair of Quick Reference markers.' }
    $newLine = $parts[0].Contains("`r`n") ? "`r`n" : "`n"
    $parts[2] = @('', '<table border="0">', '<tbody>') + $rows + @('</tbody>', '</table>', '') -join $newLine
    -join $parts
}

function updateReadme {
    $updated = getReadme
    if ($updated -cne [IO.File]::ReadAllText($readme)) { writeFileNoBom -LiteralPath $readme -Content $updated }
}

# --- Running the app

# Asks an app to close. Without -Force it waits for a window that stays open, because that is usually
# a question about unsaved work. An app without a window is stopped.
function closeApp {
    param([Diagnostics.Process[]]$Process, [switch]$Force)
    if (-not $Process) { return }
    foreach ($one in $Process) { [void]$one.CloseMainWindow() }
    $Process | Wait-Process -Timeout 5 -ErrorAction SilentlyContinue
    $told = $false
    while (-not $Force -and ($Process | Where-Object { $_.Refresh(); -not $_.HasExited -and $_.MainWindowHandle -ne 0 })) {
        if (-not $told) { Write-Host "Waiting for $($Process[0].ProcessName) to close. It may be asking about unsaved work."; $told = $true }
        Start-Sleep -Milliseconds 200
    }
    $Process | Where-Object { -not $_.HasExited } | Stop-Process -Force
    $Process | Wait-Process -Timeout 10
}

# Waits for r or q, or until $Process stops by itself.
function readAction {
    param([Diagnostics.Process]$Process)
    # Without a console there are no keys to read.
    if ([Console]::IsInputRedirected) { if ($Process) { $Process.WaitForExit() }; return }
    # Forget keys that were pressed during the build.
    while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    while (-not $Process -or -not $Process.HasExited) {
        if (-not [Console]::KeyAvailable) { Start-Sleep -Milliseconds 50; continue }
        switch ([Console]::ReadKey($true).Key) {
            { $_ -in 'R', 'UpArrow' } { return 'restart' }
            'Q' { return 'quit' }
        }
    }
}

# Builds and runs $App for .run.ps1. Any other copy that is open is closed once the build works, and opened again at the end.
function runApp {
    param([Parameter(Mandatory)][string]$App, [Parameter(Mandatory)][scriptblock]$Build, [string[]]$Arguments)
    $App = [IO.Path]::GetFullPath($App)
    $name = [IO.Path]::GetFileNameWithoutExtension($App)
    $reopen = @()
    try {
        do {
            # The build can't replace files that are in use.
            closeApp (Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object Path -eq $App) -Force
            try { & $Build | Out-Host } catch {
                if ([Console]::IsInputRedirected) { throw }
                Write-Host "`n$($_.Exception.Message)" -ForegroundColor Red
                Write-Host "r , up arrow = try again`nq = quit"
                $action = readAction
                continue
            }
            $others = @(Get-Process -Name $name -ErrorAction SilentlyContinue)
            if ($others | Where-Object { -not $_.Path }) { throw "$name is running as administrator. Close it and try again." }
            $reopen = @($reopen + $others.Path | Select-Object -Unique)
            closeApp $others

            $options = @{ FilePath = $App; WorkingDirectory = Split-Path $App; PassThru = $true }
            if ($Arguments) { $options.ArgumentList = $Arguments }
            $process = Start-Process @options
            [void]$process.Handle # Keeps the exit code readable.
            Write-Host "`n=== running $projectName $versionContents ===`nr , up arrow = rebuild and restart`nq = quit"
            $action = readAction $process
            if (-not $action -and $process.ExitCode) { throw "$projectName stopped with code $($process.ExitCode)." }
        } while ($action -eq 'restart')
    } finally {
        closeApp (Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object Path -eq $App) -Force
        foreach ($path in $reopen) { Start-Process -FilePath $path -WorkingDirectory (Split-Path $path) }
    }
}

# --- Closing the window

# True when the window was opened only to run the script named $Script, from a shortcut, Explorer or another app.
# False for a script inside another one, in a terminal that was already open, and when an agent runs it.
function testOwnWindow {
    param([string]$Script)
    if (-not $Script -or -not $IsWindows -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return $false }
    $launch = [Environment]::GetCommandLineArgs() | Select-Object -Skip 1
    if ($launch -match '^[-/]noni') { return $false }
    if (-not ($launch -match "(?<![\w.-])$([regex]::Escape((Split-Path -Leaf $Script)))(?![\w.-])")) { return $false }
    # A terminal that was already open shares its console with this process.
    $native = Add-Type -PassThru -Namespace BaseScripts -Name Console -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern uint GetConsoleProcessList(uint[] ids, uint count);
'@
    $ids = [uint[]]::new(256)
    $count = $native::GetConsoleProcessList($ids, $ids.Length)
    $count -gt 0 -and (Get-Process -Id $PID).Parent.Id -notin $ids
}

# Closes the window a script was opened in, and does nothing in any other window.
#   closeOut             Last line of a script: a short countdown, then closes.
#   closeOut -Seconds 0  Closes right away.
#   closeOut $_          In the script's trap: shows the error and waits for Enter.
function closeOut {
    param([Management.Automation.ErrorRecord]$Failure, [int]$Seconds = 3)
    $script = $MyInvocation.PSCommandPath
    if (-not (testOwnWindow $script)) { return }
    if ($Failure) {
        $Failure | Out-Host
        Write-Host "`n$(Split-Path -Leaf $script) failed. Press Enter to close." -ForegroundColor Red
        # Forget keys that were pressed while the script was still running.
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
        [void][Console]::ReadLine()
    } else {
        for ($left = $Seconds; $left -gt 0; $left--) {
            Write-Host "`rClosing in $left..." -NoNewline
            Start-Sleep -Seconds 1
        }
    }
    # Also closes a window that was opened with -NoExit.
    [Environment]::Exit([int][bool]$Failure)
}

# --- Git

function invokeGit { runNativeCommand git $args "git $args" }

# The drafts and the release state may never end up in a commit.
function assertIgnored {
    $files = @('commit.md')
    if (Test-Path -LiteralPath "$PSScriptRoot/pushRelease.ps1") { $files += 'release.md', '.scripts/releaseState.json', '.scripts/releaseState.json.tmp' }
    if (invokeGit ls-files @files) { throw 'A draft or release state file is staged or tracked.' }
    foreach ($file in $files) {
        git check-ignore -q $file
        if ($LASTEXITCODE) { throw "Missing ignore rule for $file." }
    }
}

# commit.md is the next commit message: a subject, a blank line and an optional body.
function readCommit {
    if (-not (Test-Path -LiteralPath $commitFile)) { return }
    $lines = [IO.File]::ReadAllLines($commitFile)
    if (-not $lines.Count -or -not $lines[0].Trim()) { throw 'Empty commit.md.' }
    if ($lines.Count -gt 1 -and $lines[1].Trim()) { throw 'commit.md needs a blank line after the first line.' }
    @{ Subject = $lines[0].Trim(); Body = (($lines | Select-Object -Skip 2) -join "`n").Trim() }
}

function assertSubject {
    param([Parameter(Mandatory)][string]$Subject, [switch]$Release)
    $prefix = $Release ? "$([regex]::Escape($tag)) [a-z]{2,10}[A-Z][a-z]{1,9} " : ''
    $part = '[a-z]+\.? > (?! )[^\[\]>;]+(?<! )'
    if ($Subject.Length -gt 100 -or $Subject -match '[^\x20-\x7E]' -or $Subject -cnotmatch "^$prefix\[$part(?:; $part)?\]$") {
        throw "Invalid subject. Expected $($Release ? "$tag firstSecond " : '')[label > summary] with up to two labels, in 100 plain characters or fewer."
    }
}

function saveCommit {
    param([Parameter(Mandatory)][hashtable]$Notes, [switch]$Amend)
    invokeGit add --all
    assertIgnored
    $options = @(if ($Amend) { '--amend' }; '-m', $Notes.Subject; if ($Notes.Body) { '-m', $Notes.Body })
    invokeGit commit @options
}

# The branch that is checked out, as long as origin is this project on GitHub.
function getPushBranch {
    $origin = @(git config --get-all remote.origin.pushurl)
    if (-not $origin) { $origin = @(git config --get-all remote.origin.url) }
    if ($origin.Count -ne 1 -or $origin[0] -notmatch "^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)$([regex]::Escape($ghRepo))(\.git)?/?$") {
        throw "Expected origin to push to $ghRepo on GitHub."
    }
    $branch = invokeGit branch --show-current
    if (-not $branch) { throw 'No branch is checked out.' }
    $branch
}

# The commit GitHub has for the branch. Nothing before its first push.
function getRemoteHead {
    param([Parameter(Mandatory)][string]$Branch)
    $ref = invokeGit ls-remote origin "refs/heads/$Branch"
    if ($ref) { ($ref -split '\s')[0] }
}

function assertAncestor {
    param([Parameter(Mandatory)][string]$Hash)
    git merge-base --is-ancestor $Hash HEAD
    if ($LASTEXITCODE) { throw "This branch does not contain $Hash. Fetch, and check whether the history has split." }
}

function assertPushed {
    param([Parameter(Mandatory)][string]$Branch)
    if ((getRemoteHead $Branch) -cne (invokeGit rev-parse HEAD)) { throw "origin/$Branch does not have the latest commit." }
}

function pushBranch {
    param([Parameter(Mandatory)][string]$Branch)
    invokeGit push --set-upstream origin "HEAD:refs/heads/$Branch"
    assertPushed $Branch
}

# --- This project

. "$PSScriptRoot/project.ps1"
$ghRepo = "$appPublisher/$repoName"
$appURL = "https://github.com/$ghRepo"
$downloads ??= @(getWindowsDownloads)

Set-Location -LiteralPath $repoRoot
