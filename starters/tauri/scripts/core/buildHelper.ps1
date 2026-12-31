# Running, checking, building and packing the app.

# The files in publish/ for one architecture. Everything that packs, links to or uploads them gets the names here.
function getPackage($Architecture) {
    $name = "$($projectName)_v$($appVersion)_windows-$Architecture"
    @{ Installer = "$($name)_installer.exe"; Portable = "$($name)_portable.zip" }
}

function getPackageFiles { foreach ($arch in $architectures) { (getPackage $arch).Installer; (getPackage $arch).Portable } }

function checkProject([string[]]$Selected) {
    foreach ($arch in $Selected) { checkApp $arch }
    Write-Host "$projectName $appVersion passed its checks ($($Selected -join ', '))." -ForegroundColor Green
}

function buildProject([string[]]$Selected) {
    foreach ($arch in $Selected) {
        Write-Host "=== building $projectName $appVersion $arch ==="
        $folder = "$publishFolder/build/windows-$arch"
        if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
        buildReleaseApp $arch $folder
        assertNoHomePath $folder
    }
}

# Builds, then makes an installer and a portable zip.
function packProject([string[]]$Selected) {
    $inno = (Get-Command ISCC.exe -ErrorAction SilentlyContinue)?.Source ?? "${env:ProgramFiles(x86)}/Inno Setup 6/ISCC.exe"
    if (!(Test-Path -LiteralPath $inno)) { throw 'Inno Setup 6 was not found. Get it from https://jrsoftware.org/isdl.php' }
    if (!(Test-Path -LiteralPath "$iconFolder/installer-wizard-large.png")) { makeIcons }
    if (Test-Path -LiteralPath "$publishFolder/source.txt") { Remove-Item -LiteralPath "$publishFolder/source.txt" }
    buildProject $Selected
    foreach ($arch in $Selected) {
        $package = getPackage $arch
        Remove-Item "$publishFolder/$($projectName)_v*_windows-$($arch)_*"
        runNativeCommand $inno @(
            '/Q', "/O$publishFolder", "/DAppName=$projectName", "/DAppExeName=$projectName.exe", "/DAppId=$appId"
            "/DAppVersion=$appVersion", "/DAppPublisher=$appPublisher", "/DAppURL=$appURL", "/DArch=$arch"
            "/DOutputName=$([IO.Path]::GetFileNameWithoutExtension($package.Installer))", "$PSScriptRoot/installer.iss"
        ) "$arch installer"
        Compress-Archive -Path "$publishFolder/build/windows-$arch/*" -DestinationPath "$publishFolder/$($package.Portable)"
        foreach ($file in $package.Installer, $package.Portable) { Write-Host "Made publish/$file" }
    }
}

# --- prePush

# Check, build and pack. publish/source.txt remembers what the files were made from, so a release knows if they are still current.
function runPrePush {
    $source = (testRepo) ? (getSource) : ''
    checkProject $architectures
    packProject $architectures
    if ($source -cne ((testRepo) ? (getSource) : '')) { throw 'Files changed while this was running. Run it again.' }
    writeFile "$publishFolder/source.txt" $source
}

function testPrepared {
    foreach ($file in @('source.txt') + @(getPackageFiles)) { if (!(Test-Path -LiteralPath "$publishFolder/$file")) { return $false } }
    [IO.File]::ReadAllText("$publishFolder/source.txt") -ceq (getSource)
}

# --- Icons and privacy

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

# Compilers like to leave the path of the source in the app, and with it the name of the Windows account.
function assertNoHomePath {
    param([Parameter(Mandatory)][string]$Folder)
    foreach ($file in Get-ChildItem -LiteralPath $Folder -Recurse -File -Include '*.exe', '*.dll', '*.com') {
        $bytes = [IO.File]::ReadAllBytes($file.FullName)
        foreach ($encoding in [Text.Encoding]::Latin1, [Text.Encoding]::Unicode) {
            foreach ($path in $HOME, $HOME.Replace('\', '/')) {
                if ($encoding.GetString($bytes).Contains($path, 'OrdinalIgnoreCase')) { throw "$($file.Name) contains the path of your home folder." }
            }
        }
    }
}

# --- Running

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

# Builds and runs $App for _run.ps1. Any other copy that is open is closed once the build works, and opened again at the end.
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
            Write-Host "`n=== running $projectName $appVersion ===`nr , up arrow = rebuild and restart`nq = quit"
            $action = readAction $process
            if (-not $action -and $process.ExitCode) { throw "$projectName stopped with code $($process.ExitCode)." }
        } while ($action -eq 'restart')
    } finally {
        closeApp (Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object Path -eq $App) -Force
        foreach ($path in $reopen) { Start-Process -FilePath $path -WorkingDirectory (Split-Path $path) }
    }
}
