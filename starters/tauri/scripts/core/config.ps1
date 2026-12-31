# Everything the scripts need to know about this app.
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$projectType = 'Versioned' # 'Published' makes GitHub releases. pushRelease.ps1 offers to turn it on.
$architectures = 'x64', 'arm64'
$appId = '{00000000-0000-0000-0000-000000000000}' # Never change it after a release: updates would install as a second app.


# --- How the app is compiled

function getRustTarget($Architecture) { @{ x64 = 'x86_64-pc-windows-msvc'; arm64 = 'aarch64-pc-windows-msvc' }[$Architecture] }

# Installs the npm packages when package-lock.json changed since the last time.
function installPackages {
    $installed = Get-Item -LiteralPath node_modules/.package-lock.json -ErrorAction Ignore
    if ($installed -and $installed.LastWriteTime -ge (Get-Item package-lock.json).LastWriteTime) { return }
    runNativeCommand npm @('ci', '--no-audit', '--no-fund') 'Installing the npm packages'
}

function buildDebugApp($Architecture) {
    installPackages
    runNativeCommand npx @('tauri', 'build', '--debug', '--no-bundle', '--target', (getRustTarget $Architecture), '--', '--locked') "$Architecture debug build"
}

function getDebugApp($Architecture) { "$repoRoot/src-tauri/target/$(getRustTarget $Architecture)/debug/$projectName.exe" }

function buildReleaseApp($Architecture, $Folder) {
    installPackages
    getWebViewSetup
    # Keeps the path of your home folder out of the exe, and builds the Visual C++ runtime in.
    $env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$HOME=~", '-Ctarget-feature=+crt-static' -join [char]0x1f
    try {
        runNativeCommand npx @('tauri', 'build', '--no-bundle', '--target', (getRustTarget $Architecture), '--', '--locked') "$Architecture release build"
    } finally { Remove-Item Env:CARGO_ENCODED_RUSTFLAGS }
    New-Item -ItemType Directory -Path $Folder -Force | Out-Null
    Copy-Item -LiteralPath "$repoRoot/src-tauri/target/$(getRustTarget $Architecture)/release/$projectName.exe" -Destination $Folder
}

# Tauri shows its window with Microsoft's WebView2. project.iss installs that on the few PCs that don't have it.
function getWebViewSetup {
    $file = "$repoRoot/src-tauri/target/webView2Setup.exe"
    if (Test-Path -LiteralPath $file) { return }
    New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
    Invoke-WebRequest -Uri 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile "$file.new" -TimeoutSec 60
    $signature = Get-AuthenticodeSignature -LiteralPath "$file.new"
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation, O=Microsoft Corporation,') {
        throw 'The downloaded WebView2 setup is not signed by Microsoft.'
    }
    Move-Item -LiteralPath "$file.new" -Destination $file
}

# What check.ps1 does: the page, then formatting, warnings and tests. Tests only run for the kind of PC this is.
function checkApp($Architecture) {
    $target = getRustTarget $Architecture
    installPackages
    runNativeCommand npm @('run', '--silent', 'build') 'Page check'
    $cargo = '--manifest-path', 'src-tauri/Cargo.toml'
    runNativeCommand cargo (@('fmt', '--check') + $cargo) 'Formatting check'
    runNativeCommand cargo (@('clippy', '--quiet', '--locked', '--all-targets', '--target', $target) + $cargo + @('--', '-D', 'warnings')) "$Architecture check"
    if ($Architecture -eq (getHostArchitecture)) { runNativeCommand cargo (@('test', '--quiet', '--locked', '--target', $target) + $cargo) 'Tests' }
}
