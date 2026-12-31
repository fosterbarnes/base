# Everything the scripts need to know about this app.
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$projectType = 'Versioned' # 'Published' makes GitHub releases. pushRelease.ps1 offers to turn it on.
$architectures = 'x64', 'arm64'
$appId = '{00000000-0000-0000-0000-000000000000}' # Never change it after a release: updates would install as a second app.

$csproj = "$repoRoot/src/$projectName/$projectName.csproj"

# --- How the app is compiled

function buildDebugApp($Architecture) {
    runNativeCommand dotnet @('build', $csproj, '-c', 'Debug', "-p:Platform=$Architecture", '--nologo', '-v', 'quiet') "$Architecture debug build"
}

function getDebugApp($Architecture) { "$repoRoot/src/$projectName/bin/$Architecture/Debug/net10.0-windows/$projectName.exe" }

function buildReleaseApp($Architecture, $Folder) {
    runNativeCommand dotnet @(
        'publish', $csproj, '-c', 'Release', "-p:Platform=$Architecture", '-r', "win-$Architecture", '--no-self-contained'
        '-p:PublishReadyToRun=true', '--nologo', '-v', 'quiet', '-o', $Folder
    ) "$Architecture release build"
}

# What check.ps1 does. Warnings count as errors. Add this app's tests here.
function checkApp($Architecture) {
    runNativeCommand dotnet @('build', $csproj, '-c', 'Debug', "-p:Platform=$Architecture", '--nologo', '-v', 'quiet', '-warnaserror') "$Architecture check"
}
