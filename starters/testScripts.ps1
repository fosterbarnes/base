#requires -Version 7.0
# Tests a project's bump, prePush, push and pushRelease in throwaway repos, with real Git, a fake GitHub and fake builds.
param([Parameter(Position = 0)][string]$Project, [ValidateSet('push', 'byHand', 'agent')][string]$Part, [Alias('h')][switch]$Help)
if ($Help -or !$Project) { Write-Host 'testScripts.ps1 <project folder>: tests its scripts. Nothing leaves this PC, and the project is not changed.'; return }
$ErrorActionPreference = 'Stop'
$Project = (Resolve-Path -LiteralPath $Project).ProviderPath

# Every part has its own repo, so they run at the same time.
if (!$Part) {
    $script = $PSCommandPath
    $results = 'push', 'byHand', 'agent' | ForEach-Object -Parallel {
        $output = pwsh -NoProfile -NonInteractive -File $using:script $using:Project -Part $_ 2>&1 | Out-String
        @{ Part = $_; Passed = !$LASTEXITCODE; Output = $output }
    }
    foreach ($one in $results) { Write-Host ($one.Passed ? "passed  $($one.Part)" : "FAILED  $($one.Part)`n$($one.Output)") }
    if ($results | Where-Object { !$_.Passed }) { throw 'Some script tests failed.' }
    return
}

$root = Join-Path ([IO.Path]::GetTempPath()) "scripts-$([guid]::NewGuid())"
$mock = @{ releases = @(); packs = 0; checks = 0; opened = 0; answers = [Collections.Queue]::new() }

function expect($Condition, [string]$Message) { if (!$Condition) { throw "Test failed: $Message" } }
function rejects([scriptblock]$Action, [string]$Pattern) {
    try { & $Action | Out-Null } catch {
        if ($_.Exception.Message -notmatch $Pattern) { throw }
        return
    }
    throw "Expected an error matching '$Pattern'"
}
function localGit {
    git @args
    if ($LASTEXITCODE) { throw "git $args failed" }
}
function head { localGit rev-parse HEAD }
function pushed { "$(localGit ls-remote origin refs/heads/main)".Split("`t")[0] }
function subject { localGit log -1 --format=%s }
function setText([string]$Path, [string]$Text) { [IO.File]::WriteAllText("$PWD/$Path", "$Text`n") }

# Types for the person. A question nobody expected fails the test.
function answer { $mock.answers.Clear(); foreach ($one in $args) { $mock.answers.Enqueue($one) } }
function Read-Host([string]$Prompt) {
    if ($mock.sneaky -and $Prompt -match 'Publish') { setText change.txt $mock.sneaky }
    if (!$mock.answers.Count) { throw "Unexpected question: $Prompt" }
    $mock.answers.Dequeue()
}
function Start-Process { $mock.opened++ }

# Answers like the GitHub CLI. As there, a release only gets its tag when it is published.
function gh {
    if ($mock.noGitHub) { throw 'This must not ask GitHub for releases.' }
    $global:LASTEXITCODE = 0
    switch ("$($args[0]) $($args[1])") {
        'release list' { return ConvertTo-Json -InputObject @($mock.releases | Select-Object tagName, isDraft, isLatest) }
        'release delete' { $mock.releases = @($mock.releases | Where-Object tagName -CNE $args[2]) }
        'release create' {
            expect (!($mock.releases | Where-Object tagName -CEQ $args[2])) 'one release per tag'
            $options = @{}
            for ($i = 3; $i -lt 11; $i += 2) { $options[$args[$i]] = $args[$i + 1] }
            $release = [pscustomobject]@{ tagName = $args[2]; isDraft = $true; isLatest = $false; title = $options['--title']; commit = $options['--target']
                text = [IO.File]::ReadAllText($options['--notes-file']); files = @($args[11..99] | ForEach-Object { @{ Name = Split-Path -Leaf $_; Text = (Get-Content $_) } }) }
            $mock.releases += $release
            if ($mock.failUpload) { $global:LASTEXITCODE = 1; return }
            expect ((pushed) -eq $release.commit) 'the commit is on GitHub before the release'
            foreach ($other in $mock.releases) { $other.isLatest = $false }
            $release.isDraft = $false; $release.isLatest = $true
            localGit push -q origin "$($release.commit):refs/tags/$($release.tagName)"
        }
        default { throw "Unexpected: gh $args" }
    }
}

# The project's own scripts, with a config.ps1 and builds that need no compiler.
function newRepo([string]$Type = 'Published') {
    New-Item -ItemType Directory -Path "$root/test checkout" -Force | Out-Null
    Set-Location "$root/test checkout"
    [Environment]::CurrentDirectory = "$PWD"
    # Some projects leave out scripts they have no use for. Those come from a starter.
    Copy-Item -LiteralPath "$PSScriptRoot/wpf/scripts" -Destination scripts -Recurse
    Copy-Item -Path "$Project/scripts/*" -Destination scripts -Recurse -Force
    Copy-Item -LiteralPath "$Project/.gitignore" -Destination .
    setText scripts/core/config.ps1 @"
`$projectName = 'sample'
`$repoName = 'sample-repo'
`$appPublisher = 'fosterbarnes'
`$projectType = '$Type'
`$architectures = 'x64', 'arm64'
function checkApp { `$mock.checks++; if (`$mock.failCheck) { throw 'Check failed' } }
"@
    [IO.File]::AppendAllText("$PWD/scripts/core/buildHelper.ps1", @'

function packProject {
    $mock.packs++
    if ($mock.failPack) { throw 'Build failed' }
    New-Item -ItemType Directory $publishFolder -Force | Out-Null
    foreach ($file in getPackageFiles) { Set-Content "$publishFolder/$file" "$appVersion $(Get-Content change.txt)" }
}
'@)
    setText README.md "# sample`n<!-- Quick Reference -->`n<!-- End Quick Reference -->`nThe end"
    setText VERSION 0.1.0
    setText change.txt original
    localGit init -q -b main
    if (!(Test-Path -LiteralPath "$Project/scripts/prePush.ps1")) { [IO.File]::AppendAllText("$PWD/.git/info/exclude", "/publish/`n") }
    foreach ($pair in @('core.hooksPath', "$root/none"), @('commit.gpgSign', 'false'), @('core.autocrlf', 'false'), @('user.name', 'test'), @('user.email', 'test@example.test')) { localGit config @pair }
    localGit add -f README.md # Some projects ignore *.md, but have their README in Git.
    if (!(Test-Path -LiteralPath "$Project/VERSION")) { localGit add -f VERSION } # Without a version, a project may ignore that name.
    localGit init -q --bare -b main "$root/origin.git"
    localGit remote add origin https://github.com/fosterbarnes/sample-repo
    localGit config "url.$root/origin.git.insteadOf" https://github.com/fosterbarnes/sample-repo
}

function expectReleased([string]$Version, [string]$Source) {
    $release = $mock.releases | Where-Object isLatest
    expect ($release.tagName -ceq "v$Version" -and $release.commit -eq (head) -and (pushed) -eq (head)) "v$Version is public, on the pushed commit"
    expect (@($mock.releases | Where-Object tagName -CEQ "v$Version").Count -eq 1) 'no draft is left behind'
    expect ($release.files.Count -eq 4 -and !($release.files | Where-Object Text -CNE "$Version $Source")) 'every file was built from this source'
    expect ((localGit show HEAD:change.txt) -eq $Source -and !(localGit status --porcelain)) 'the source is committed'
    foreach ($file in $release.files) { expect (localGit show HEAD:README.md | Select-String -SimpleMatch "download/v$Version/$($file.Name)`"") "the README links to $($file.Name)" }
    expect (!(Test-Path commit.md) -and !(Test-Path release.md)) 'the drafts are gone'
}

$parts = @{}
$parts.push = {
    newRepo
    # --- bump
    foreach ($case in @('major', '1.0.0'), @('+', '1.0.0'), @('minor', '0.2.0'), @('-++', '0.2.0'), @('patch', '0.1.1'), @('', '0.1.1'), @('--', '0.0.0')) {
        & ./scripts/bump.ps1 $case[0]
        expect ((Get-Content VERSION) -ceq $case[1]) "bump $($case[0])"
        setText VERSION 0.1.0
    }
    rejects { & ./scripts/bump.ps1 '---' } "can't go down"
    rejects { & ./scripts/bump.ps1 nonsense } 'Unknown argument'
    # --- by hand
    answer ''
    rejects { & ./scripts/push.ps1 } 'no message'
    answer 'my first push'
    & ./scripts/push.ps1
    expect ((head) -eq (pushed) -and (subject) -eq 'my first push' -and $mock.opened -eq 1 -and !$mock.packs) 'the first push'
    answer
    & ./scripts/push.ps1
    setText change.txt typed
    & ./scripts/push.ps1 'typed message'
    expect ((subject) -eq 'typed message') 'a typed message'
    setText change.txt file
    setText commit.md "from a file`n`nBody"
    & ./scripts/push.ps1
    expect ((subject) -eq 'from a file' -and (localGit log -1 --format=%b) -match 'Body' -and !(Test-Path commit.md)) 'commit.md'
    # --- agents
    setText change.txt agent
    rejects { & ./scripts/push.ps1 -Agent } 'Missing commit.md'
    foreach ($bad in 'bad', '[a > x; b > y; c > z]', "[a > caf$([char]0xe9)]", "[a > $('x' * 95)]", 'v0.1.0 ggGg [a > b]') {
        setText commit.md $bad
        rejects { & ./scripts/push.ps1 -Agent } 'Invalid subject'
    }
    setText commit.md "[a > b]`nno blank line"
    rejects { & ./scripts/push.ps1 -Agent } 'blank line'
    setText commit.md '[fix > keep zones]'
    setText VERSION 0.2.0
    rejects { & ./scripts/push.ps1 -Agent } 'version changed'
    setText VERSION 0.1.0
    & ./scripts/push.ps1 -Agent
    expect ((head) -eq (pushed) -and (subject) -eq '[fix > keep zones]' -and $mock.opened -eq 4) 'an agent push'
    # --- things that are wrong
    $rules = Get-Content .gitignore -Raw
    setText .gitignore '/commit.md'
    rejects { & ./scripts/push.ps1 x } 'release.md would end up'
    setText .gitignore $rules
    localGit clone -q "$root/origin.git" "$root/other"
    localGit -C "$root/other" -c user.name=test -c user.email=test@example.test commit -q --allow-empty -m elsewhere
    localGit -C "$root/other" push -q
    rejects { & ./scripts/push.ps1 behind } 'Run git pull'
    localGit remote set-url origin https://github.com/someone/else
    rejects { & ./scripts/push.ps1 } 'instead of fosterbarnes/sample-repo'
    localGit remote remove origin
    rejects { & ./scripts/push.ps1 } "isn't connected to GitHub yet"
    Remove-Item .git -Recurse -Force
    rejects { & ./scripts/push.ps1 } "isn't a Git repo yet"
    & ./scripts/prePush.ps1
    expect ($mock.checks -eq 2 -and $mock.packs -eq 1) 'prePush works without a repo'
}

$parts.byHand = {
    # --- a new project: never pushed, and releases still turned off
    newRepo Versioned
    answer n
    & ./scripts/pushRelease.ps1
    expect ((Get-Content scripts/core/config.ps1 -Raw) -match "'Versioned'") 'no means no'
    answer y 'hello world' 'First version' '' y
    & ./scripts/pushRelease.ps1
    expectReleased 0.1.0 original
    expect ($mock.packs -eq 1 -and (subject) -ceq 'v0.1.0 hello world' -and $mock.releases[0].text -ceq '- First version') 'a forgotten prePush runs, and the text is what was typed'
    answer
    rejects { & ./scripts/pushRelease.ps1 } 'already released. Run bump'

    # --- bump, prePush, pushRelease, with second thoughts
    setText change.txt second
    & ./scripts/bump.ps1
    & ./scripts/prePush.ps1
    expect (!(localGit status --porcelain README.md)) 'prePush leaves the README alone'
    $before = head
    answer '' Faster '- Smaller' '' n
    & ./scripts/pushRelease.ps1
    expect ((head) -eq $before -and $mock.releases.Count -eq 1 -and !(localGit status --porcelain README.md)) 'saying no changes nothing'
    answer 'better' y
    & ./scripts/pushRelease.ps1
    expectReleased 0.1.1 second
    expect ($mock.packs -eq 2) 'the files that were tried out are the ones published'
    expect ($mock.releases[1].text -match "^- Faster\n- Smaller\n\n.*compare/v0\.1\.0\.\.\.v0\.1\.1\)$") 'notes are kept, with a changelog link'

    # --- edited after prePush, and pushed before the release
    & ./scripts/bump.ps1 minor
    & ./scripts/prePush.ps1
    setText change.txt third
    & ./scripts/push.ps1 'just saving'
    expect ($mock.releases.Count -eq 2) 'a push never releases'
    setText release.md '- Third'
    answer '' y
    & ./scripts/pushRelease.ps1
    expectReleased 0.2.0 third
    expect ($mock.packs -eq 4 -and (subject) -ceq 'v0.2.0') 'old files are made again, and Enter uses the version'

    # --- edited while the last question is on screen
    & ./scripts/bump.ps1
    $before = head
    setText release.md '- Fourth'
    $mock.sneaky = 'sneaky'
    answer fourth y
    rejects { & ./scripts/pushRelease.ps1 } 'Nothing was committed'
    expect ((head) -eq $before) 'files that were not built are never released'
    $mock.sneaky = $null
    answer fourth y
    & ./scripts/pushRelease.ps1
    expectReleased 0.2.1 sneaky

    # --- downloads with names of their own, for other systems too
    setText scripts/core/config.ps1 (Get-Content scripts/core/config.ps1 -Raw).Replace("'x64', 'arm64'", "'x64', 'mac', 'linux'")
    [IO.File]::AppendAllText("$PWD/scripts/core/config.ps1", "`$downloads = @{ x64 = 'app.exe'; mac = `"mac-`$appVersion.zip`"; linux = 'app.deb', 'app.AppImage' }`n")
    & ./scripts/bump.ps1
    setText release.md '- Fifth'
    answer fifth y
    & ./scripts/pushRelease.ps1
    expectReleased 0.2.2 sneaky
    expect ($mock.releases[-1].files.Name -ccontains 'mac-0.2.2.zip') 'a download name can have the version in it'
}

$parts.agent = {
    newRepo
    localGit add --all
    localGit commit -qm start
    localGit push -q -u origin main
    $before = head
    setText change.txt fixed
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Missing commit.md'
    setText commit.md '[fix > keep zones]'
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Invalid subject'
    setText commit.md "v0.1.0 ggGg [fix > keep zones]`n`nPrivate explanation"
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'empty release.md'
    setText release.md '- Kept zones in place.'
    expect (!$mock.packs) 'mistakes in the text are found before a long build'
    foreach ($problem in 'failCheck', 'failPack') {
        $mock[$problem] = $true
        rejects { & ./scripts/pushRelease.ps1 -Agent } 'failed'
        $mock[$problem] = $false
        expect ((head) -eq $before -and !$mock.releases -and (Test-Path commit.md) -and !(localGit status --porcelain README.md)) "$problem leaves nothing to clean up"
    }
    # --- the push fails, then the upload fails, then it works
    localGit config "url.$root/missing.git.pushInsteadOf" https://github.com/fosterbarnes/sample-repo
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'does not appear|instead of|failed'
    localGit config --unset "url.$root/missing.git.pushInsteadOf"
    $mock.failUpload = $true
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Publishing the release failed'
    expect ($mock.releases[0].isDraft -and !(localGit ls-remote origin refs/tags/v0.1.0)) 'a failed upload is not public'
    $packs = $mock.packs
    $mock.failUpload = $false
    & ./scripts/pushRelease.ps1 -Agent
    expectReleased 0.1.0 fixed
    expect ($mock.packs -eq $packs -and $mock.releases[0].title -ceq 'sample v0.1.0 ggGg' -and $mock.releases[0].text -notmatch 'Private') 'the same files, a codename and separate notes'
    & ./scripts/bump.ps1 '--'
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Run bump'

    # --- a project without GitHub releases
    setText VERSION 0.1.0
    setText scripts/core/config.ps1 (Get-Content scripts/core/config.ps1 -Raw).Replace("'Published'", "'Versioned'")
    $mock.noGitHub = $true
    setText commit.md 'v0.1.1 clearMoon [fix > update the sample]'
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Run bump'
    & ./scripts/bump.ps1
    $before = head
    $mock.failCheck = $true
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Check failed'
    expect ((head) -eq $before) 'nothing is committed before the checks pass'
    $mock.failCheck = $false
    & ./scripts/pushRelease.ps1 -Agent
    expect ((head) -eq (pushed) -and (head) -ne $before -and !(localGit ls-remote origin refs/tags/v0.1.1)) 'the version is pushed, without a release'

    # --- a project without codenames
    [IO.File]::AppendAllText("$PWD/scripts/core/config.ps1", "`$codenames = `$false`n")
    & ./scripts/bump.ps1
    setText commit.md 'v0.1.2 clearMoon [fix > update the sample]'
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Invalid subject'
    setText commit.md 'v0.1.2 [fix > update the sample]'
    & ./scripts/pushRelease.ps1 -Agent
    expect ((head) -eq (pushed) -and (subject) -ceq 'v0.1.2 [fix > update the sample]') 'a version without a codename'

    # --- a project with its codename in VERSION, in a download and in a file made from it
    [IO.File]::AppendAllText("$PWD/scripts/core/config.ps1", @'
$codenames = $true
$projectType = 'Published'
$downloads = @{ x64 = "app-$appVersion-$appCodename.exe", 'app.zip'; arm64 = 'arm.exe', 'arm.zip' }
function newCodename { 'randomName' }
function updateFiles { writeFile "$repoRoot/made.txt" $appCodename; writeFile $readme ([IO.File]::ReadAllText($readme).Replace('The end', "The end of $appCodename")) }
'@)
    $mock.noGitHub = $false
    [IO.File]::WriteAllText("$PWD/VERSION", "0.1.2`noldName`n")
    & ./scripts/bump.ps1 minor wittyTeapot
    expect ([IO.File]::ReadAllText("$PWD/VERSION") -ceq "0.2.0`nwittyTeapot`n") 'bump with a codename'
    rejects { & ./scripts/bump.ps1 patch Teapot } 'Unknown argument'
    & ./scripts/bump.ps1
    expect ([IO.File]::ReadAllText("$PWD/VERSION") -ceq "0.2.1`nrandomName`n") 'bump picks a codename'
    setText release.md '- Teapots'
    setText commit.md 'v0.2.1 otherName [feat. > add teapots]'
    rejects { & ./scripts/pushRelease.ps1 -Agent } 'Expected v0.2.1 randomName'
    setText commit.md 'v0.2.1 randomName [feat. > add teapots]'
    & ./scripts/pushRelease.ps1 -Agent
    $release = $mock.releases | Where-Object isLatest
    expect ($release.title -ceq 'sample v0.2.1 randomName' -and $release.files.Name -ccontains 'app-0.2.1-randomName.exe') 'the codename from VERSION'
    expect ((localGit show HEAD:made.txt) -ceq 'randomName' -and (localGit show HEAD:README.md | Select-String -SimpleMatch 'The end of randomName') -and
        !(localGit status --porcelain)) 'files made from others are in the release commit'
    setText change.txt late
    setText commit.md '[fix > push with a codename]'
    & ./scripts/push.ps1 -Agent
    expect ((head) -eq (pushed)) 'an ordinary push with a codename in VERSION'

    # --- a project that only pushes, without a version
    setText scripts/core/config.ps1 "`$projectName = 'sample'`n`$repoName = 'sample-repo'`n`$appPublisher = 'fosterbarnes'`n`$projectType = 'Versioned'`n`$architectures = @()"
    localGit rm -q VERSION
    localGit commit -qam 'no version'
    localGit push -q
    setText change.txt unversioned
    setText commit.md '[fix > push without a version]'
    & ./scripts/push.ps1 -Agent
    expect ((head) -eq (pushed) -and (subject) -ceq '[fix > push without a version]') 'a push without a version'
}

$directory = [Environment]::CurrentDirectory
Push-Location
try {
    $env:GIT_ALLOW_PROTOCOL = 'file'
    & $parts[$Part]
} finally {
    Pop-Location
    [Environment]::CurrentDirectory = $directory
    if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force }
}
