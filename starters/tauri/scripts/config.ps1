$projectType = 'Versioned'
$targets = @{} # targets
$packages = @{} # packages
$projectName = 'starter'
$repoName = 'starter'
$appPublisher = 'fosterbarnes'
$exeName = 'starter.exe'
$appId = '{00000000-0000-0000-0000-000000000000}' # Make one with New-Guid. Never change it after a release: updates would install as a second app.
$bundleId = 'com.fosterbarnes.starter'
$versionFiles = @{
    'src-tauri/Cargo.toml' = '(?<=^\[package\]\r?\nname = "starter"\r?\nversion = ")[^"]+'
    'src-tauri/Cargo.lock' = '(?<=\[\[package\]\]\r?\nname = "starter"\r?\nversion = ")[^"]+'
}
