#requires -Version 7.0
# Snapshot an explicit edit plan, including files that will be created or moved.
param(
    [Parameter(Mandatory,Position=0)][string]$Project,
    [Parameter(Mandatory,Position=1)][string[]]$Files,
    [string]$Destination = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'base-align/snapshots')
)
$ErrorActionPreference = 'Stop'
$projectDir = Get-Item -LiteralPath $Project -Force
if (!$projectDir.PSIsContainer -or $projectDir.PSProvider.Name -ne 'FileSystem') { throw 'Expected a project directory.' }
$root = $projectDir.FullName
$parent = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Destination)
function checkPath($Path) {
    for ($node = $Path; $node; $node = Split-Path -Parent $node) {
        $entry = Get-Item -LiteralPath $node -Force -ErrorAction SilentlyContinue
        if ($entry -and $entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Choose a direct path without links: $node" }
    }
}
checkPath $root
checkPath $parent
$relative = [IO.Path]::GetRelativePath($root,$parent)
if (![IO.Path]::IsPathRooted($relative) -and $relative -notmatch '^\.\.([\\/]|$)') { throw 'Snapshots must be outside the project.' }
$items = foreach ($name in $Files) {
    $name = $name.Replace('\','/')
    if ($name -match ':|(^|/)(\.{1,2}|\.git|)(/|$)' -or [IO.Path]::IsPathRooted($name)) { throw "Invalid relative path: $name" }
    $path = Join-Path $root $name
    checkPath $path
    $exists = Test-Path -LiteralPath $path
    if ($exists -and !(Test-Path -LiteralPath $path -PathType Leaf)) { throw "List individual files under $name." }
    [pscustomobject]@{ Path=$name; Existed=$exists; SHA256=if ($exists) { (Get-FileHash -LiteralPath $path).Hash } }
}
if (!$items -or @($items.Path | Sort-Object -Unique).Count -ne $Files.Count) { throw 'Supply unique file paths.' }
$folder = Join-Path $parent "$($projectDir.Name)-$(Get-Date -Format yyyyMMdd-HHmmss)-$([guid]::NewGuid().ToString('N'))"
[void][IO.Directory]::CreateDirectory($folder)
if (!$IsWindows) {
    & chmod 700 $folder
    if ($LASTEXITCODE) { throw 'Could not restrict snapshot access.' }
}
foreach ($item in $items) {
    if (!$item.Existed) { continue }
    $copy = Join-Path "$folder/files" $item.Path
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy))
    [IO.File]::Copy((Join-Path $root $item.Path),$copy)
    if ((Get-FileHash -LiteralPath $copy).Hash -cne $item.SHA256) { throw "Snapshot verification failed for $($item.Path)." }
}
foreach ($item in $items) {
    $path = Join-Path $root $item.Path
    if ($item.Existed -ne (Test-Path -LiteralPath $path) -or
        ($item.Existed -and (Get-FileHash -LiteralPath $path).Hash -cne $item.SHA256)) {
        throw "Project changed during snapshot: $($item.Path)"
    }
}
$manifest = @{ Project=$root; CreatedUtc=[DateTime]::UtcNow; Files=@($items) } | ConvertTo-Json -Depth 4
[IO.File]::WriteAllText("$folder/manifest.json",$manifest)
if ([IO.File]::ReadAllText("$folder/manifest.json") -cne $manifest) { throw 'Snapshot manifest verification failed.' }
$folder
