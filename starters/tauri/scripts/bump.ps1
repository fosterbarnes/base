#requires -Version 7.0
# Changes the version.
. "$PSScriptRoot/core/scriptHelper.ps1"
trap { closeOut $_; break }
# $args instead of param(), because PowerShell doesn't pass flags like -++ through.
$flag = "$args".Trim()
# At a prompt PowerShell drops a lone --, so look for it in what was typed.
if (-not $flag -and "$($MyInvocation.Statement)" -match '\s--\s*$') { $flag = '--' }
if ($flag -in '-h', '-help', '--help') {
    Write-Host @'
bump.ps1                      Patch bump
bump.ps1 major / + / -+       Major bump
bump.ps1 minor / ++ / -++     Minor bump
bump.ps1 patch / +++ / -+++   Patch bump
bump.ps1 -                    Major bump down
bump.ps1 --                   Minor bump down
bump.ps1 ---                  Patch bump down
'@
    return
}
$names = @{ major = '+'; minor = '++'; patch = '+++' }
if ($names[$flag]) { $flag = $names[$flag] }
$parts = [int[]]$appVersion.Split('.')
if ($flag -notmatch "^(-?\+{1,$($parts.Count)}|-{1,$($parts.Count)}|)$") { throw "Unknown argument: $flag" }

$down = $flag -match '^-+$'
$size = $flag ? $flag.Length - [int]($flag.StartsWith('-+')) : $parts.Count
if (-not $down) { $parts[$size - 1]++ } elseif ($parts[$size - 1] -gt 0) { $parts[$size - 1]-- } else { throw "$appVersion can't go down there." }
for ($i = $size; $i -lt $parts.Count; $i++) { $parts[$i] = 0 }
$new = $parts -join '.'
writeFile $versionFile "$new`n"
Write-Host "Version $appVersion -> $new"
closeOut
