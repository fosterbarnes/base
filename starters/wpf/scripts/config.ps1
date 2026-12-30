$supportedTargets = 'Windows-x64','Windows-arm64'
$projectType = 'Versioned'
$targets = @{ Windows = 'x64', 'arm64' }
$packages = @{ Windows = 'installer', 'zip' }
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$exeName = 'starter.exe'
$appId = '{00000000-0000-0000-0000-000000000000}' # Never change it after a release: updates would install as a second app.

$csproj = "$repoRoot/src/starter/starter.csproj"
