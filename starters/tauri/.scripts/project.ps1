# What is different about this project. Loaded by scriptHelper.ps1, which lists what else can be set here.
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$exeName = 'starter.exe'
$appId = '{00000000-0000-0000-0000-000000000000}' # Make one with New-Guid. Never change it after a release: updates would install as a second app.
$versionFiles = @{
    'src-tauri/Cargo.toml' = '(?<=^\[package\]\r?\nname = "starter"\r?\nversion = ")[^"]+'
    'src-tauri/Cargo.lock' = '(?<=\[\[package\]\]\r?\nname = "starter"\r?\nversion = ")[^"]+'
}

function getAppPath {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    "$repoRoot/src-tauri/target/$($Architecture -eq 'arm64' ? 'aarch64' : 'x86_64')-pc-windows-msvc/$($Configuration.ToLowerInvariant())/$exeName"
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
    $options = @('tauri', 'build', '--no-bundle', '--target', (Split-Path -Leaf (Split-Path (Split-Path $app))))
    $before = $env:CARGO_ENCODED_RUSTFLAGS
    if ($Configuration -eq 'Release') {
        # Keeps the path of your home folder out of the exe, and builds the Visual C++ runtime in.
        $env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$HOME=~", '-Ctarget-feature=+crt-static' -join [char]0x1f
    } else {
        $options += '--debug'
    }
    try {
        installPackages | Out-Host
        runNativeCommand npx ($options + '--', '--locked') "$Configuration $Architecture build" | Out-Host
    } finally { $env:CARGO_ENCODED_RUSTFLAGS = $before }
    $app
}

# Gets Microsoft's installer for WebView2, which .installer/project.iss runs on PCs that don't have it.
function getWebView2Setup {
    $file = "$repoRoot/src-tauri/target/webView2Setup.exe"
    New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
    Invoke-WebRequest -Uri 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile $file -TimeoutSec 60
    $signature = Get-AuthenticodeSignature -LiteralPath $file
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation, O=Microsoft Corporation,') {
        Remove-Item -LiteralPath $file
        throw 'The downloaded WebView2 setup is not signed by Microsoft.'
    }
}
