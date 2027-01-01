# Everything the scripts need to know about this app.
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$projectType = 'Versioned' # 'Published' makes GitHub releases. pushRelease.ps1 offers to turn it on.
$architectures = 'x64', 'arm64', 'mac', 'linux'
$appId = '{00000000-0000-0000-0000-000000000000}' # Never change it after a release: updates would install as a second app.

. "$PSScriptRoot/remoteHelper.ps1"

# --- How the app is compiled

function getRustTarget($Architecture) { @{ x64 = 'x86_64-pc-windows-msvc'; arm64 = 'aarch64-pc-windows-msvc' }[$Architecture] }

function buildDebugApp { runNativeCommand cargo @('build', '--locked') 'Debug build' }

function getDebugApp { "$repoRoot/target/debug/$projectName$($IsWindows ? '.exe' : '')" }

function buildReleaseApp($Architecture, $Folder) {
    if ($Architecture -in 'mac', 'linux') { buildElsewhere $Architecture $Folder; return }
    # Keeps the path of your home folder out of the exe, and builds the Visual C++ runtime in.
    $env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$HOME=~", '-Ctarget-feature=+crt-static' -join [char]0x1f
    try {
        runNativeCommand cargo @('build', '--locked', '--release', '--target', (getRustTarget $Architecture)) "$Architecture release build"
    } finally { Remove-Item Env:CARGO_ENCODED_RUSTFLAGS }
    New-Item -ItemType Directory -Path $Folder -Force | Out-Null
    Copy-Item -LiteralPath "$repoRoot/target/$(getRustTarget $Architecture)/release/$projectName.exe" -Destination $Folder
}

# What check.ps1 does: formatting, warnings and tests. Tests only run for the kind of PC this is.
function checkApp($Architecture) {
    $own = $Architecture -eq (getHostArchitecture)
    # From another system, this only makes sure that the computer for it is on. Its build finds the rest.
    if (!$own -and $Architecture -in 'mac', 'linux') { testMachine $Architecture; return }
    $target = getRustTarget $Architecture
    $options = @('--locked'; if ($target) { '--target', $target })
    runNativeCommand cargo @('fmt', '--check') 'Formatting check'
    runNativeCommand cargo (@('clippy', '--all-targets') + $options + @('--', '-D', 'warnings')) "$Architecture check"
    if ($own) { runNativeCommand cargo (@('test', '--quiet') + $options) 'Tests' }
}
