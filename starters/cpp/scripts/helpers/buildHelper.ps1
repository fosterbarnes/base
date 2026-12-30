function getVisualStudio {
    $vswhere = "${env:ProgramFiles(x86)}/Microsoft Visual Studio/Installer/vswhere.exe"
    $path = (Test-Path -LiteralPath $vswhere) ? (& $vswhere -latest -version '[18.0,19.0)' -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath) : ''
    if (-not $path) { throw 'Visual Studio 2026 with the C++ tools was not found.' }
    $path
}

function assertProjectTools {
    param($architectures)
    $tools = "$(getVisualStudio)/VC/Tools/MSVC"
    foreach ($arch in $architectures) {
        if (!(Test-Path "$tools/*/bin/Host*/$arch/cl.exe")) { throw "Missing Visual C++ tools for $arch." }
    }
}

function getAppPath {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    "$repoRoot/build/$Architecture/$Configuration/$exeName"
}

# Builds the app and returns its path.
function buildApp {
    param([Parameter(Mandatory)][string]$Configuration, [Parameter(Mandatory)][string]$Architecture)
    runNativeCommand "$(getVisualStudio)/MSBuild/Current/Bin/amd64/MSBuild.exe" @(
        "$repoRoot/src/starter.vcxproj", '/m', '/nologo', '/verbosity:quiet', '/clp:Summary'
        "/p:Configuration=$Configuration", "/p:Platform=$Architecture"
    ) "$Configuration $Architecture build" | Out-Host
    getAppPath $Configuration $Architecture
}
