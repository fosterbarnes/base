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
    "$repoRoot/target/$(getRustTarget $Architecture)/$($Configuration.ToLowerInvariant())/$($IsWindows ? $exeName : $projectName)"
}

# Builds the app and returns its path.
function buildApp {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    $app = getAppPath $Configuration $Architecture
    $options = @('build', '--locked', '--target', (getRustTarget $Architecture))
    $before = $env:CARGO_ENCODED_RUSTFLAGS
    if ($Configuration -eq 'Release') {
        $options += '--release'
        # Keeps the path of your home folder out of the exe, and builds the Visual C++ runtime in.
        $env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$HOME=~"
        if ($IsWindows) { $env:CARGO_ENCODED_RUSTFLAGS += [char]0x1f + '-Ctarget-feature=+crt-static' }
    }
    try { runNativeCommand cargo $options "$Configuration $Architecture build" | Out-Host } finally { $env:CARGO_ENCODED_RUSTFLAGS = $before }
    $app
}

function assertProjectTools {
    param($architectures)
    Get-Command cargo, rustc -ErrorAction Stop | Out-Null
    foreach ($arch in expandArchitectures $architectures) {
        $triple = getRustTarget $arch
        $lib = runNativeCommand rustc @('--print','target-libdir','--target',$triple) "Rust $triple"
        if (!(Test-Path "$lib/libstd-*.rlib")) { throw "Install the Rust target $triple." }
    }
}
