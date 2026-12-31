# Everything the scripts need to know about this app.
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$projectType = 'Versioned' # 'Published' makes GitHub releases. pushRelease.ps1 offers to turn it on.
$architectures = 'x64', 'arm64'
$appId = '{00000000-0000-0000-0000-000000000000}' # Never change it after a release: updates would install as a second app.


# --- How the app is compiled

function getRustTarget($Architecture) { @{ x64 = 'x86_64-pc-windows-msvc'; arm64 = 'aarch64-pc-windows-msvc' }[$Architecture] }

function buildDebugApp($Architecture) {
    runNativeCommand cargo @('build', '--locked', '--target', (getRustTarget $Architecture)) "$Architecture debug build"
}

function getDebugApp($Architecture) { "$repoRoot/target/$(getRustTarget $Architecture)/debug/$projectName.exe" }

function buildReleaseApp($Architecture, $Folder) {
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
    $target = getRustTarget $Architecture
    runNativeCommand cargo @('fmt', '--check') 'Formatting check'
    runNativeCommand cargo @('clippy', '--locked', '--all-targets', '--target', $target, '--', '-D', 'warnings') "$Architecture check" 2>&1 | Tee-Object -Variable output | Out-Host
    # Clippy only stops for warnings about Rust, not for those about .slint files.
    if ("$output" -match 'warning: ') { throw "$Architecture check failed: fix the warnings above." }
    if ($Architecture -eq (getHostArchitecture)) { runNativeCommand cargo @('test', '--quiet', '--locked', '--target', $target) 'Tests' }
}
