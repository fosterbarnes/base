#requires -Version 7.0
# Makes a project from every starter, runs its checks and builds its downloads.
# Run it after changing a starter or a shared script. It isn't part of a push or release, because it takes a while.
param([ValidateSet('rust', 'cpp', 'tauri')][string[]]$Starter = @('rust', 'cpp', 'tauri'), [string]$Folder, [Alias('h')][switch]$Help)
if ($Help) {
    Write-Host @'
testStarters.ps1 [-Starter rust,cpp,tauri] [-Folder <path>]: builds the starters as new projects would.
They are built in a temporary folder that is deleted, or in -Folder, which keeps them.
'@
    return
}
$ErrorActionPreference = 'Stop'
$root = $Folder ? (New-Item -ItemType Directory -Path $Folder -Force).FullName : (Join-Path ([IO.Path]::GetTempPath()) "starters-$([guid]::NewGuid())")
try {
    foreach ($name in $Starter) {
        Write-Host "=== $name starter ==="
        & "$PSScriptRoot/newProject.ps1" $name "$root/my-$name-app"
        pwsh -NoProfile -NonInteractive -File "$root/my-$name-app/.scripts/prePush.ps1"
        if ($LASTEXITCODE) { throw "The $name starter failed." }
    }
    Write-Host 'All starters passed.' -ForegroundColor Green
} finally {
    if (-not $Folder -and (Test-Path -LiteralPath $root)) { Remove-Item -LiteralPath $root -Recurse -Force }
}
