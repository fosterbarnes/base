function expandArchitectures($Architectures) {
    if ('universal' -in $Architectures) { return 'x64','arm64' }
    $Architectures
}

function getRustTarget($Architecture) {
    $cpu = @{ x64='x86_64'; arm64='aarch64'; x86='i686' }[$Architecture]
    $system = @{ Windows='pc-windows-msvc'; macOS='apple-darwin'; Linux='unknown-linux-gnu' }[(getHostPlatform)]
    "$cpu-$system"
}

function getAppPath {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    "$repoRoot/src-tauri/target/$(getRustTarget $Architecture)/$($Configuration.ToLowerInvariant())/$($IsWindows ? $exeName : $projectName)"
}

# Installs the npm packages when package-lock.json changed since the last time.
function installPackages {
    $installed = Get-Item -LiteralPath node_modules/.package-lock.json -ErrorAction SilentlyContinue
    if (-not $installed -or $installed.LastWriteTime -lt (Get-Item package-lock.json).LastWriteTime) {
        runNativeCommand npm @('ci', '--no-audit', '--no-fund') 'npm ci'
    }
}

# Builds the app and returns its path.
function buildApp {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    $app = getAppPath $Configuration $Architecture
    $options = @('tauri', 'build', '--no-bundle', '--target', (getRustTarget $Architecture))
    $before = $env:CARGO_ENCODED_RUSTFLAGS
    if ($Configuration -eq 'Release') {
        # Keeps the path of your home folder out of the exe, and builds the Visual C++ runtime in.
        $env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$HOME=~"
        if ($IsWindows) { $env:CARGO_ENCODED_RUSTFLAGS += [char]0x1f + '-Ctarget-feature=+crt-static' }
    } else {
        $options += '--debug'
    }
    try {
        installPackages | Out-Host
        runNativeCommand npx ($options + '--', '--locked') "$Configuration $Architecture build" | Out-Host
    } finally { $env:CARGO_ENCODED_RUSTFLAGS = $before }
    $app
}

function assertProjectTools {
    param($architectures)
    Get-Command cargo, rustc, npm, npx -ErrorAction Stop | Out-Null
    foreach ($arch in expandArchitectures $architectures) {
        $triple = getRustTarget $arch
        $lib = runNativeCommand rustc @('--print','target-libdir','--target',$triple) "Rust $triple"
        if (!(Test-Path "$lib/libstd-*.rlib")) { throw "Install the Rust target $triple." }
    }
}
