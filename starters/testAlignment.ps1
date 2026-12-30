#requires -Version 7.0
# No compilers, network or live project edits.
$ErrorActionPreference = 'Stop'
$base = Split-Path $PSScriptRoot
$scan = "$base/compareProject.ps1"
$snapshot = "$base/scripts/snapshotProject.ps1"
$test = Join-Path ([IO.Path]::GetTempPath()) "base-alignment-$([guid]::NewGuid())"
$backups = "$test/snapshots"

function expect($condition, $message) {
    if (!$condition) { throw $message }
}
function reject($action, $pattern) {
    try { & $action | Out-Null } catch {
        if ($_.Exception.Message -notlike $pattern) { throw }
        return
    }
    throw "Expected rejection matching $pattern"
}
function tree($folder) {
    (Get-ChildItem -LiteralPath $folder -File -Recurse -Force | Sort-Object FullName | ForEach-Object {
        $_.FullName + '=' + (Get-FileHash -LiteralPath $_.FullName).Hash
    }) -join '|'
}
function assess($folder, $expected) {
    $before = tree $folder
    $rows = & $scan $folder -PassThru
    expect ($expected -in $rows.Detail) "Missing $expected for $folder"
    expect ((tree $folder) -ceq $before) "Comparison wrote to $folder"
    $rows
}

try {
    foreach ($type in 'rust','tauri','cpp','wpf') {
        $app = "$test/sample-$type"
        & "$PSScriptRoot/newProject.ps1" $type $app
        $rows = assess $app 'Current layout'
        expect ('Differs from base' -notin $rows.Detail) "False drift on $type"
        expect ('Review' -notin $rows.Group) "False warning on $type"
        $expected = @{rust='Rust / Slint';tauri='Tauri';cpp='C++';wpf='WPF'}[$type]
        expect ($expected -in $rows.Detail) "Manifest detection failed on $type"

        $configPath = "$app/scripts/config.ps1"
        $original = [IO.File]::ReadAllText($configPath)
        [IO.File]::WriteAllText($configPath, $original.Replace("'Versioned'", "'Published'"))
        Rename-Item "$app/scripts/pushRelease.ps1" paused.tmp
        $rows = assess $app 'Incomplete layout'
        expect ('scripts/pushRelease.ps1' -in $rows.Path) 'Missing release command overlooked'
        [IO.File]::WriteAllText($configPath, $original.Replace("'Versioned'", "'Publshed'"))
        $rows = assess $app 'Incomplete layout'
        expect ($rows.Detail -like 'Unknown project type*') 'Invalid project type missed'
        [IO.File]::WriteAllText($configPath, $original)
        $rows = assess $app 'Current layout'
        expect ('Review' -notin $rows.Group) 'Versioned project required publication'
        Rename-Item "$app/scripts/paused.tmp" pushRelease.ps1
        foreach ($required in 'run','agentPush','helpers/buildHelper') {
            Rename-Item "$app/scripts/$required.ps1" missing.tmp
            $result = & $scan $app -PassThru
            expect ($result.Where({$_.Group -eq 'Review' -and $_.Path -eq "scripts/$required.ps1"}).Count) "Missed missing $required"
            expect ('Current layout' -notin $result.Detail) 'Incomplete app reported as current'
            $parent = Split-Path "$app/scripts/$required.ps1"
            Rename-Item "$parent/missing.tmp" (Split-Path "$required.ps1" -Leaf)
        }
        Add-Content "$app/scripts/build.ps1" '# project extension'
        Set-Content "$app/scripts/localTask.ps1" 'throw "Never execute this file"'
        Set-Content "$app/scripts/remoteHelper.ps1" 'throw "private-marker"'
        Add-Content "$app/scripts/config.ps1" 'throw "Do not load configuration"'
        Set-Content "$app/scripts/releaseState.json" 'private-marker'
        $rows = assess $app 'Current layout'
        expect ($rows.Where({$_.Path -eq 'scripts/build.ps1'}).Detail -contains 'Differs from base') "Missed build drift on $type"
        expect ($rows.Detail -contains 'Additional project script') "Missed custom script on $type"
        expect ($rows.Detail -like 'Pending release*') "Missed pending release on $type"
        expect (($rows | ConvertTo-Json) -notmatch 'private-marker') 'Private state leaked'

        Rename-Item -LiteralPath "$app/scripts/bump.ps1" -NewName newVersion.ps1
        $rows = assess $app 'Mixed layout'
        expect ('Legacy role -> bump' -in $rows.Detail) 'Legacy command not identified'
        Rename-Item -LiteralPath "$app/scripts" -NewName .scripts
        $rows = assess $app 'Legacy layout'
        expect ($rows.Detail -like 'Pending release*') 'Legacy state not detected'

        $plain = "$test/plain $type"
        New-Item -ItemType Directory -Path $plain | Out-Null
        foreach ($file in $rows.Where({$_.Group -eq 'Project' -and $_.Detail -eq $expected})) {
            $target = "$plain/$($file.Path)"
            [void][IO.Directory]::CreateDirectory((Split-Path $target))
            Copy-Item -LiteralPath "$app/$($file.Path)" -Destination $target
        }
        $rows = assess $plain 'No established base layout detected'
        expect ($expected -in $rows.Detail) 'Missing framework on plain app'
        $plan = $rows.Where({$_.Group -eq 'Adoption'})
        expect ($plan.Detail -like 'Create project-owned*') "Missing first adoption on $type"
        foreach ($role in 'config','bump','run','check','build','pack','agentPush') {
            expect ($plan.Detail -like "*$role.ps1*") "Missing $role on $type"
        }
        expect ('VERSION' -in $plan.Path) 'Missing version plan'
        # Rehearse the structural move, preserving the custom implementation.
        $paths = foreach ($file in Get-ChildItem -LiteralPath "$app/.scripts" -File -Recurse) {
            $relative = [IO.Path]::GetRelativePath("$app/.scripts",$file.FullName).Replace('\','/')
            ".scripts/$relative"
            if ($file.Name -eq 'newVersion.ps1') { 'scripts/bump.ps1' } else { "scripts/$relative" }
        }
        # Pending state was synthetic. Clear it before testing the approved move.
        Remove-Item -LiteralPath "$app/.scripts/releaseState.json"
        $paths = $paths | Where-Object { $_ -notlike '*/releaseState.json' }
        $saved = & $snapshot $app -Files $paths -Destination $backups
        Rename-Item -LiteralPath "$app/.scripts" -NewName scripts
        Rename-Item -LiteralPath "$app/scripts/newVersion.ps1" -NewName bump.ps1
        $rows = assess $app 'Current layout'
        expect ((Get-FileHash "$app/scripts/build.ps1").Hash -eq (Get-FileHash "$saved/files/.scripts/build.ps1").Hash) 'Custom build lost'
        expect ((Get-FileHash "$app/scripts/bump.ps1").Hash -eq (Get-FileHash "$saved/files/.scripts/newVersion.ps1").Hash) 'Renamed file lost'
        Write-Host "$type passed across plain, legacy, mixed, current and customized projects."
    }

    # Existing tooling without Git or a matching starter.
    $fork = "$test/upstream"
    [void][IO.Directory]::CreateDirectory("$fork/Scripts")
    [void][IO.Directory]::CreateDirectory("$fork/.github/workflows")
    Set-Content "$fork/Scripts/build.ps1" 'throw "Never run this"'
    Set-Content "$fork/Scripts/config.ps1" 'throw "Never import this"'
    Set-Content "$fork/.github/workflows/build.yml" 'steps:', '  - run: .\Scripts\build.ps1', '  - run: .\Scripts\private-marker.ps1'
    $rows = assess $fork 'No established base layout detected'
    expect ($rows.Where({$_.Group -eq 'Adoption' -and $_.Path -ceq 'Scripts/' -and $_.Detail -like 'Reuse*'}).Count -eq 1) 'Lost existing folder casing'
    expect ($rows.Where({$_.Group -eq 'Review' -and $_.Path -eq 'Scripts/build.ps1'}).Count) 'Existing command overlooked'
    expect ($rows.Where({$_.Group -eq 'Adoption' -and $_.Line -eq 2}).Count) 'Missing workflow evidence'
    $display = & $scan $fork
    expect ($display -like '*Reuse existing tooling*') 'First adoption hidden in summary'
    expect (!($display -like '*private-marker*')) 'Private workflow name leaked'

    # Rehearse the approved agent step on a standalone utility with no starter.
    $utility = "$test/utility"
    [void][IO.Directory]::CreateDirectory($utility)
    Set-Content "$utility/count.ps1" 'param([string]$Text) ($Text -split "\s+").Count'
    $original = tree $utility
    $rows = assess $utility 'No established base layout detected'
    expect ($rows.Detail -like 'Create project-owned*') 'Unrecognized utility skipped'
    $shared = 'bump','helpers/scriptHelper','push','agentPush'
    $paths = @('VERSION','scripts/config.ps1','scripts/run.ps1','scripts/check.ps1') + @($shared | ForEach-Object { "scripts/$_.ps1" })
    $saved = & $snapshot $utility -Files $paths -Destination $backups
    expect ((tree $utility) -ceq $original) 'Snapshot changed utility'
    [void][IO.Directory]::CreateDirectory("$utility/scripts/helpers")
    foreach ($name in $shared) { Copy-Item "$base/scripts/$name.ps1" "$utility/scripts/$name.ps1" }
    (Get-Content "$base/scripts/config.ps1") -replace "'base'","'utility'" | Set-Content "$utility/scripts/config.ps1"
    Set-Content "$utility/VERSION" '1.0.0'
    Set-Content "$utility/scripts/run.ps1" '& "$PSScriptRoot/../count.ps1" @args'
    Set-Content "$utility/scripts/check.ps1" 'if ((& "$PSScriptRoot/run.ps1" "two words") -ne 2) { throw "Word count failed" }'
    & "$utility/scripts/check.ps1"
    Push-Location
    try { & "$utility/scripts/bump.ps1" patch } finally { Pop-Location }
    expect ((Get-Content "$utility/VERSION") -eq '1.0.1') 'Adopted bump failed'
    $rows = assess $utility 'Current layout'
    expect ('Adoption' -notin $rows.Group) 'Still proposing first adoption'
    Write-Host 'First adoption, utility execution, check and version bump passed.'

    $app = "$test/dirty copy"
    [void][IO.Directory]::CreateDirectory($app)
    git init -q $app
    if ($LASTEXITCODE) { throw 'Git init failed' }
    Set-Content "$app/staged.txt" old
    git -C $app add staged.txt
    if ($LASTEXITCODE) { throw 'Git add failed' }
    Set-Content "$app/staged.txt" edited
    Set-Content "$app/.gitignore" '/publish','/local.txt'
    Set-Content "$app/local.txt" ignored
    [IO.File]::WriteAllBytes("$app/new.bin",[byte[]](0,1,255))
    Set-Content "$app/.gitattributes" 'staged.txt filter=safetytest'
    git -C $app config filter.safetytest.clean 'echo touched > filter-ran; cat'
    $rows = assess $app 'No established base layout detected'
    expect (!(Test-Path -LiteralPath "$app/filter-ran")) 'Git ran a project filter'
    expect ('AM' -in $rows.Detail -and '??' -in $rows.Detail) 'Missing tracked edits or untracked files'
    Set-Content "$app/AGENTS.md" 'Private instructions'
    Add-Content "$app/.gitignore" '/AGENTS.md'
    $rows = assess $app 'No established base layout detected'
    expect ($rows.Detail -contains 'Ignored. Keep private.') 'Ignored instructions missed'
    git -C $app add -f AGENTS.md
    $rows = assess $app 'No established base layout detected'
    expect ($rows.Detail -contains 'Tracked. Preserve repository instructions.') 'Tracked instructions missed'
    $before = tree $app
    $single = & $snapshot $app -Files new.bin -Destination $backups
    expect ((Get-FileHash "$single/files/new.bin").Hash -eq (Get-FileHash "$app/new.bin").Hash) 'Single-file backup failed'
    $copy = & $snapshot $app -Files staged.txt,new.bin,local.txt,scripts/check.ps1 -Destination $backups
    $manifest = Get-Content "$copy/manifest.json" -Raw | ConvertFrom-Json
    expect ($manifest.Files.Count -eq 4 -and !$manifest.Files[3].Existed) 'New path not recorded'
    expect ((Get-Content "$copy/files/staged.txt") -eq 'edited') 'Snapshot missed unstaged changes'
    expect ((Get-Content "$copy/files/local.txt") -eq 'ignored') 'Snapshot missed ignored file'
    Set-Content "$app/new.bin" overwritten
    Copy-Item -LiteralPath "$copy/files/new.bin" -Destination "$app/new.bin" -Force
    expect ((tree $app) -ceq $before) 'Recovery failed'
    reject { & $snapshot $app -Files ../outside -Destination $backups } 'Invalid relative*'
    reject { & $snapshot $app -Files .git/config -Destination $backups } 'Invalid relative*'
    reject { & $snapshot $app -Files README.md -Destination "$app/bad" } 'Snapshots must*'
    expect ((tree $app) -ceq $before) 'Rejection wrote to project'
    Write-Host 'Read-only comparison and snapshot recovery passed.'
} finally {
    if (Test-Path -LiteralPath $test) {
        $resolved = (Resolve-Path -LiteralPath $test).ProviderPath
        if ($resolved -ne [IO.Path]::GetFullPath($test) -or (Split-Path $resolved -Leaf) -notmatch '^base-alignment-[0-9a-f-]{36}$') { throw 'Unexpected test path' }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
