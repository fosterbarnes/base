#requires -Version 7.0
# Read only. Never dot-source files or run build tools from the project.
param([Parameter(Position=0)][string]$Project, [switch]$PassThru, [Alias('h')][switch]$Help)
if ($Help -or !$Project) {
    Write-Host 'compareProject.ps1 <folder> [-PassThru]   Inspect a project against this checkout of base.'
    return
}
$ErrorActionPreference = 'Stop'
$dir = Get-Item -LiteralPath $Project -Force
if (!$dir.PSIsContainer -or $dir.PSProvider.Name -ne 'FileSystem') { throw 'Choose a project directory.' }
$root = $dir.FullName
$rows = [Collections.Generic.List[object]]::new()
function note($Group, $Path, $Detail, $Line = 0) {
    $Path = $Path -replace '[\x00-\x1f\x7f]', '?'
    $rows.Add([pscustomobject]@{ Group=$Group; Path=$Path; Line=$Line; Detail=$Detail })
}

# Look for manifests, instructions and workflow files. Do not walk linked trees or build output.
$files = @{}
function inventory($Folder, $Depth) {
    foreach ($item in Get-ChildItem -LiteralPath $Folder -Force) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
        $path = [IO.Path]::GetRelativePath($root,$item.FullName).Replace('\','/')
        if ($item.PSIsContainer) {
            if ($Depth -ge 6 -or $item.Name -match '^(node_modules|target|publish|bin|obj|dist|build|vendor|packages|out|coverage|private|secrets)$') { continue }
            if ($item.Name.StartsWith('.') -and $item.Name -notin '.scripts','.installer','.version','.github') { continue }
            if (Test-Path -LiteralPath "$($item.FullName)/.git") { continue }
            inventory $item.FullName ($Depth+1)
        } elseif ($path -match '^(?:build[^/]*\.(?:sh|py|rs)|(?:appveyor|azure-pipelines)\.ya?ml|\.github/actions/[^/]+/action\.ya?ml|(?:.*/)?pubspec\.yaml|\.?scripts/(?:helpers/)?[^/]+|\.?installer/.+\.iss|\.version/[^/]+|VERSION|README\.md|AGENTS\.md|\.gitignore|\.github/workflows/[^/]+\.ya?ml|(?:.*/)?(?:Cargo\.toml|package\.json|tauri\.conf\.json|CMakeLists\.txt|Directory\.Build\.props|[^/]+\.(?:csproj|vcxproj|slnx?|fsproj)))$') {
            $files[$path] = $item
        }
    }
}
inventory $root 0
function readText($path) {
    $item = $files[$path]
    if (!$item) { return '' }
    if ($item.Length -gt 2MB) { note Review $path 'Skipped large file'; return '' }
    [IO.File]::ReadAllText($item.FullName).Replace("`r`n","`n")
}
$names = @($files.Keys | Sort-Object)
$frameworks = @()
foreach ($path in $names) {
    $kind = switch -Regex ($path) {
        '^build.*\.sh$' { 'Shell build' }
        '^build\.py$' { 'Python build' }
        '(^|/)pubspec\.yaml$' { if ((readText $path) -match '(?m)^\s*flutter:') { 'Flutter' } else { 'Dart' } }
        '\.csproj$' { if ((readText $path) -match '<UseWPF>\s*true') { 'WPF' } else { 'C#' } }
        '\.vcxproj$|CMakeLists\.txt$' { 'C++' }
        '(^|/)Cargo\.toml$' { if ((readText $path) -match '(?m)^\s*slint\s*=') { 'Rust / Slint' } else { 'Rust' } }
        '(^|/)tauri\.conf\.json$' { 'Tauri' }
        '(^|/)package\.json$' { 'Node package' }
    }
    if ($kind) { note Project $path $kind; $frameworks += $kind }
}
$framework = if ('Tauri' -in $frameworks) { 'tauri' } elseif ('Rust / Slint' -in $frameworks -or 'Rust' -in $frameworks) { 'rust' } elseif ('WPF' -in $frameworks) { 'wpf' } elseif ('C++' -in $frameworks) { 'cpp' }
$desktop = [bool]$framework -and $root -ne $PSScriptRoot
$current = @('VERSION','scripts/config.ps1','scripts/bump.ps1','scripts/push.ps1','scripts/agentPush.ps1')
$configText = readText 'scripts/config.ps1'
$mode = if ($configText -match '(?m)^\s*\$projectType\s*=\s*[''"]([^''"]*)[''"]') { $Matches[1] }
$invalidMode = $null -ne $mode -and $mode -notin 'Versioned','Published'
if ($invalidMode) { note Review 'scripts/config.ps1' 'Unknown project type. Expected Versioned or Published.' }
if ($mode -eq 'Published') { $current += 'scripts/pushRelease.ps1' }
# Both flat and nested helpers are valid. Flag broken literal imports, not missing template files.
if ($files['scripts/config.ps1']) {
    foreach ($path in $names -match '^scripts/(?:run|check|build|pack|push|agentPush|pushRelease|bump)\.ps1$') {
        foreach ($match in [regex]::Matches((readText $path), '(?im)^\.\s+"\$PSScriptRoot[/\\]((?:helpers[/\\])?[\w.-]+\.ps1)"')) {
            $dependency = 'scripts/' + $match.Groups[1].Value.Replace('\','/')
            if (!$files[$dependency] -and $dependency -notin $current) { $current += $dependency }
        }
    }
}
if ($desktop) { $current += 'scripts/run.ps1','scripts/check.ps1','scripts/build.ps1','scripts/pack.ps1' }
$missing = @($current | Where-Object { !$files.ContainsKey($_) })
$legacy = @($names -match '^\.version/version$|^\.?scripts/(project|prePush|newVersion|buildInstaller|buildUpdater|\.run)\.ps1$|^\.scripts/(scriptHelper|agentPush|pushRelease|build)\.ps1$')
$layout = if ($files['.scripts/agentPush.ps1'] -and !$files['.scripts/build.ps1'] -and !$files['scripts/config.ps1']) { 'Legacy push integration' }
          elseif (!$missing.Count -and !$legacy.Count -and !$invalidMode) { 'Current layout' }
          elseif (!$legacy.Count -and $files['scripts/config.ps1'] -and ($files['scripts/agentPush.ps1'] -or $null -ne $mode)) { 'Incomplete layout' }
          elseif ($files['scripts/agentPush.ps1'] -or ($files['scripts/config.ps1'] -and ($files['scripts/bump.ps1'] -or $files['scripts/scriptHelper.ps1'] -or $configText -match '(?m)^\s*\$projectType\s*='))) { 'Mixed layout' }
          elseif ($legacy.Count) { 'Legacy layout' } else { 'No established base layout detected' }
note Project $dir.Name $layout
$first = $layout -eq 'No established base layout detected'
$folders = @(Get-ChildItem -LiteralPath $root -Force | Where-Object Name -eq 'scripts')
if ($first) {
    if (!$folders.Count) {
        note Adoption 'scripts/' 'Create project-owned scripts for the existing workflow'
    } elseif ($folders.Count -gt 1 -or !$folders[0].PSIsContainer -or ($folders[0].Attributes -band [IO.FileAttributes]::ReparsePoint) -or (Test-Path -LiteralPath "$($folders[0].FullName)/.git")) {
        note Review 'scripts' 'Resolve the path conflict before adding scripts'
    } else {
        note Adoption "$($folders[0].Name)/" 'Reuse existing tooling. Preserve callers and check path casing.'
    }
    note Adoption 'VERSION' 'Trace the current version source and reconcile it with config.ps1 and bump.ps1'
    note Adoption 'Workflow' 'Map run.ps1, check.ps1, build.ps1 and pack.ps1 to applicable project tasks'
    note Adoption 'Git' 'Plan push.ps1, agentPush.ps1 and scriptHelper.ps1. Confirm whether this project publishes.'
    foreach ($path in $names -match '^scripts/(run|config|bump|check|build|pack|push|agentPush|pushRelease|scriptHelper|releaseHelper)\.ps1$') {
        note Review $path 'Existing command. Inspect callers and adapt in place.'
    }
} elseif ($missing.Count -and $desktop -and !$files['scripts/config.ps1']) {
    note Layout 'Desktop reference' ("Absent here: " + ($missing -join ', '))
}
foreach ($folder in Get-ChildItem -LiteralPath $root -Force -Directory) {
    if ($folder.Name -in '.scripts','.installer','.version','.res','scripts','installer','res') { note Layout "$($folder.Name)/" 'Present' }
}
$mapping = @{ '.run'='run'; project='config'; newVersion='bump'; prePush='check and pack'; buildUpdater='build'; buildInstaller='pack' }
# Compare only to the matching script. Normalize line endings and the generated project name.
$references = @{}
foreach ($folder in 'scripts','starters/common/scripts',"starters/$framework/scripts") {
    if (!$desktop -and $folder -ne 'scripts') { continue }
    if (Test-Path -LiteralPath "$PSScriptRoot/$folder") {
        foreach ($file in Get-ChildItem -LiteralPath "$PSScriptRoot/$folder" -Filter *.ps1 -File -Recurse) {
            if ($folder -eq 'scripts' -and $file.BaseName -notin 'agentPush','push','bump','scriptHelper') { continue }
            $references[$file.Name] = $file
        }
    }
}
$rules = [ordered]@{
    'Independent release notes check' = 'independent.*release\.md|nonempty notes in release\.md'
    'Application packaging' = '\.(?:ipa|dmg|appimage)\b'
    'CLI companion' = '(?:-console\.exe|\$console\s*=.*\.com|^#define ConsoleName)'
    'Installer identity' = '^\s*(?:AppId|\$appId)\s*='
    'Installer payload' = '^\s*Source:'
    'PATH or startup integration' = '^\s*(?:Name:\s*addtopath|Root:.*Environment|\w*RunKey\s*=)'
    'Runtime dependency' = '^\s*(?:function\s+HasRuntime|RuntimeURL\s*=)|crt-static|vc_redist'
    'Build provenance check' = '^\s*function\s+\w*(?:BuildStamp|BuildIdentity)'
    'Generated content or website' = '^\s*(?:function\s+)?(updateGeneratedFiles|syncWeb|updateReadme|writeFeatures)\b'
    'Version source' = '^\s*(?:\$version(?:Build|Tag|Folder|Files|Pattern)?\s*=|<Version>|<ApplicationVersion>|function getVersion\b)'
    'Static download URL' = '/releases/latest/download/'
    'Managed download markers' = '<!-- Quick Reference -->'
    'Legacy path or command' = '(?:^|[/\\\s`"''(])\.(scripts|installer|version|res)[/\\]|(?:newVersion|prePush|buildInstaller|buildUpdater)\.ps1'
    'Build command' = '(?:runNativeCommand\s+|^\s*)(cargo|dotnet|npm|npx|cmake|msbuild)\b|MSBuild\.exe'
    'Architecture selection' = '^\s*(?:\$targets\s*=|@\{\s*Architecture\s*=|ArchitecturesAllowed=)'
    'Packaging choices' = '^\s*\$packages\s*='
    'Machine-specific path' = '[A-Za-z]:[\\/]Users[\\/]|/(Users|home)/[^/]+/'
}
foreach ($path in $names) {
    $file = $files[$path]
    if ($file.Name -match '^releaseState\.json(\.tmp)?$') { note Review $path 'Pending release state. Inspect before migration.'; continue }
    if ($file.Name -match 'remoteHelper|private|secret|\.local\.') { continue }
    if ($file.Name -in 'mac.ps1','signing.ps1') { note Scripts $path 'Platform integration (contents skipped)'; continue }
    if ($path -match '^\.?scripts/') {
        if ($file.Name -eq 'snapshotProject.ps1' -and $root -eq $PSScriptRoot) { continue }
        if ($file.Extension -ne '.ps1') {
            if ($file.Extension -in '.pl','.js','.mjs','.py','.sh','.nuspec' -or $file.Name -eq 'agentPush.json') {
                note Scripts $path 'Additional project tooling'
            }
            continue
        }
        $ref = $references[$file.Name]
        if ($mapping.ContainsKey($file.BaseName)) { note Scripts $path ("Legacy role -> " + $mapping[$file.BaseName]) }
        elseif (!$ref) { note Scripts $path 'Additional project script' }
        elseif ($file.Name -eq 'config.ps1') { note Scripts $path 'Project configuration' }
        else {
            $expected = [IO.File]::ReadAllText($ref.FullName).Replace("`r`n","`n")
            if ($desktop -and $ref.FullName.StartsWith([IO.Path]::GetFullPath("$PSScriptRoot/starters/$framework/"))) {
                $expected = $expected -creplace '\bstarter\b',$dir.Name
                if ($file.Name -eq 'buildHelper.ps1') {
                    $support = [IO.File]::ReadAllText("$PSScriptRoot/starters/common/buildSupport.ps1").Replace("`r`n","`n")
                    $expected = $expected.TrimEnd() + "`n`n" + $support
                }
            }
            if ($expected -ceq (readText $path)) { note Scripts $path 'Matches base'; continue }
            note Scripts $path 'Differs from base'
        }
    }
    if ($path -match '^(\.github/(workflows|actions)/|appveyor\.yml|azure-pipelines\.yml)') { note Workflow $path 'CI workflow' }
    if ($path -match '^(VERSION|\.version/[^/]+)$') {
        $value = ((readText $path) -split '\n')[0].Trim()
        note Version $path ($value -match '^\d+\.\d+\.\d+$' ? $value : 'Version metadata') 1
        continue
    }
    if ($path -match '^build[^/]*\.(sh|py|rs)$') { note Workflow $path 'Build integration' }
    $seen = @{}
    $line = 0
    foreach ($text in (readText $path).Split("`n")) {
        $line++
        if ($path -match '(Cargo\.toml|package\.json)$' -and $text -match '^\s*"?version"?\s*[:=]\s*"(\d+\.\d+\.\d+)"') { note Version $path $Matches[1] $line }
        if ($path -match '/config\.ps1$' -and $text -match '^\s*\$(targets|packages)\s*=\s*@\{([a-zA-Z0-9.,; =''"]+)\}') {
            $field = $Matches[1]
            $values = $Matches[2].Trim()
            $allowed = '^(Windows|macOS|Linux|x64|arm64|x86|universal|installer|exe|zip|dmg|tar\.gz|deb|appimage)$'
            $words = $values -split '[\s,;=''"]+' | Where-Object { $_ -and $_ -notmatch $allowed }
            if (!$words -and $values) { note Project $path "$field = $values" $line }
        }
        if ($path -match '/config\.ps1$' -and $text -match '^\s*\$projectType\s*=\s*[''"](Versioned|Published)[''"]') { note Project $path $Matches[1] $line }
        if ($first -and $path -match '\.ya?ml$' -and $text -notmatch '^\s*#' -and $text -match '\b(dotnet (?:build|test|publish)|scripts[/\\][\w.-]+\.ps1)\b') {
            $command = $Matches[1]
            if ($command -match 'remoteHelper|private|secret|\.local\.|signing\.ps1') { continue }
            if (!$seen[$command]) {
                note Adoption $path "Trace existing workflow step ($command)" $line
                $seen[$command] = $true
            }
        }
        foreach ($rule in $rules.Keys) {
            if (!$seen[$rule] -and $text -match $rules[$rule]) {
                note Evidence $path $rule $line
                $seen[$rule] = $true
            }
        }
    }
}
if (!$first -and ($files['scripts/config.ps1'] -or $layout -eq 'Mixed layout')) {
    foreach ($name in $missing | Sort-Object) {
        note Review $name 'Missing command or referenced file'
    }
}
$ignore = (readText '.gitignore').Split("`n")
foreach ($item in 'commit.md','release.md','publish/','scripts/releaseState.json','scripts/remoteHelper.ps1') {
    if (!$desktop -and $item -in 'publish/','scripts/remoteHelper.ps1') { continue }
    if ($item.TrimEnd('/') -notin $ignore -and ('/' + $item.TrimEnd('/')) -notin $ignore -and "/$item" -notin $ignore) { note Ignore $item 'No explicit root ignore entry. Check patterns.' }
}
if (Test-Path -LiteralPath "$root/.git") {
    # Disable optional index writes and external filesystem monitoring.
    $gitArgs = @('--no-optional-locks','-C',$root,'-c','core.fsmonitor=false','-c','core.untrackedCache=false')
    # Git status can invoke configured clean filters. Disable them for this inspection.
    $drivers = & git @gitArgs config --name-only --get-regexp '^filter\..*\.(clean|process|required)$'
    if ($LASTEXITCODE -gt 1) { throw 'Could not inspect local Git filter settings.' }
    foreach ($driver in $drivers) {
        $gitArgs += '-c', ($driver + ($driver -match '\.required$' ? '=false' : '='))
    }
    if ($files['AGENTS.md']) {
        if (& git @gitArgs ls-files -- AGENTS.md) {
            note Git 'AGENTS.md' 'Tracked. Preserve repository instructions.'
        } else {
            & git @gitArgs check-ignore -q -- AGENTS.md
            if ($LASTEXITCODE -eq 0) { note Git 'AGENTS.md' 'Ignored. Keep private.' }
            elseif ($LASTEXITCODE -eq 1) { note Review 'AGENTS.md' 'Untracked. Check visibility before staging.' }
            else { throw 'Could not check AGENTS.md visibility.' }
        }
    }
    $tracked = & git @gitArgs ls-files -- 'publish/' 'commit.md' 'release.md' ':(glob)**/releaseState.json*' ':(glob)**/remoteHelper.ps1'
    if ($tracked) { note Review 'Git index' "Tracked output, drafts or private state ($(@($tracked).Count) paths). Inspect locally." }
    $state = & git @gitArgs status --porcelain=v1 --untracked-files=normal --ignore-submodules=all
    if ($LASTEXITCODE) { note Git '.' 'Status unavailable' }
    elseif (!$state) { note Git '.' 'Clean' }
    else {
        foreach ($entry in $state) {
            $path = $entry.Substring(3)
            if ($path -match 'remoteHelper|private|secret|\.env\b|\.ssh/|\.claude/') { note Git '(private path)' 'Review locally'; continue }
            note Git $path $entry.Substring(0,2).Trim()
        }
    }
} else { note Git '.' 'No Git metadata at project root' }
if ($PassThru) { return $rows }
foreach ($section in 'Adoption','Project','Version','Review','Git','Layout','Scripts','Workflow','Ignore','Evidence') {
    $entries = @($rows | Where-Object Group -eq $section)
    if ($section -eq 'Project') { $entries = $entries | Sort-Object { $_.Path -ne $dir.Name } -Stable }
    if (!$entries.Count) { continue }
    Write-Output "`n$section"
    $same = @($entries | Where-Object Detail -eq 'Matches base')
    if ($same.Count) { Write-Output "  $($same.Count) scripts match base" }
    if ($section -eq 'Evidence') {
        $entries = $entries | Sort-Object { $_.Detail -in 'Legacy path or command','Build command' }, Path, Line
    }
    $visible = @($entries | Where-Object Detail -ne 'Matches base')
    if ($visible.Count -gt 12) { Write-Output "  Showing 12 of $($visible.Count). Use -PassThru for all findings." }
    foreach ($row in $visible | Select-Object -First 12) {
        $where = if ($row.Line) { "$($row.Path):$($row.Line)" } else { $row.Path }
        Write-Output ("  {0,-40} {1}" -f $where,$row.Detail)
    }
}
