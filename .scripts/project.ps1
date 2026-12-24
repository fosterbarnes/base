# What is different about this project. Loaded by scriptHelper.ps1, which lists what else can be set here.
$projectName = 'base'
$repoName = 'base'
$appPublisher = 'fosterbarnes'
$exeName = 'base.exe'
$appId = '{B5A5B85A-7E22-46ED-AE61-BASE00000002}' # Never change it after a release: updates would install as a second app.

$csproj = "$repoRoot/src/base/base.csproj"
$updaterCsproj = "$repoRoot/src/baseUpdater/baseUpdater.csproj"

function publishProject {
    param([Parameter(Mandatory)][string]$Project, [Parameter(Mandatory)][string]$Architecture)
    runNativeCommand dotnet @(
        'publish', $Project, '-c', 'Release', "-p:Platform=$Architecture", '-r', "win-$Architecture", '--no-self-contained'
        '-p:PublishReadyToRun=true', '-o', "$buildFolder/$Architecture"
    ) "$Architecture build"
}
