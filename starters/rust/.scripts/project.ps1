# What is different about this project. Loaded by scriptHelper.ps1, which lists what else can be set here.
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$exeName = 'starter.exe'
$appId = '{00000000-0000-0000-0000-000000000000}' # Make one with New-Guid. Never change it after a release: updates would install as a second app.
$versionFiles = @{
    'Cargo.toml' = '(?<=^\[package\]\r?\nname = "starter"\r?\nversion = ")[^"]+'
    'Cargo.lock' = '(?<=\[\[package\]\]\r?\nname = "starter"\r?\nversion = ")[^"]+'
}

function getAppPath {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    "$repoRoot/target/$($Architecture -eq 'arm64' ? 'aarch64' : 'x86_64')-pc-windows-msvc/$($Configuration.ToLowerInvariant())/$exeName"
}

# Builds the app and returns its path.
function buildApp {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    $app = getAppPath $Configuration $Architecture
    $options = @('build', '--locked', '--target', (Split-Path -Leaf (Split-Path (Split-Path $app))))
    $before = $env:CARGO_ENCODED_RUSTFLAGS
    if ($Configuration -eq 'Release') {
        $options += '--release'
        # Keeps the path of your home folder out of the exe, and builds the Visual C++ runtime in.
        $env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$HOME=~", '-Ctarget-feature=+crt-static' -join [char]0x1f
    }
    try { runNativeCommand cargo $options "$Configuration $Architecture build" | Out-Host } finally { $env:CARGO_ENCODED_RUSTFLAGS = $before }
    $app
}
