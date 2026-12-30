#requires -Version 7.0
param(
    [Parameter(Position=0)]$Target,
    [Parameter(ValueFromRemainingArguments)][object[]]$More,
    [Alias('h')][switch]$Help
)
if ($Help) { Write-Host 'build.ps1 [targets separated by spaces]  Build release binaries in publish/build/. Default is native. Examples: x64 arm64, Windows, Linux-x64, all.'; return }
. "$PSScriptRoot/helpers/scriptHelper.ps1"
trap { closeOut $_; break }
. "$PSScriptRoot/helpers/buildHelper.ps1"

function buildTarget($Architecture) {
    $id = "$(getHostPlatform)-$Architecture"
    $folder = "$buildFolder/$($id.ToLowerInvariant())"
    $apps = @(foreach ($arch in expandArchitectures $Architecture) { buildApp Release $arch })
    deleteDir $folder
    New-Item -ItemType Directory -Path $folder | Out-Null
    if ($IsMacOS) {
        $bundle = "$folder/$projectName.app"
        $bin = "$bundle/Contents/MacOS"
        New-Item -ItemType Directory -Path $bin | Out-Null
        if ($apps.Count -eq 1) { Copy-Item -LiteralPath $apps[0] -Destination $bin }
        else { runNativeCommand lipo (@('-create') + $apps + @('-output',"$bin/$projectName")) 'Mac executable' }
        writeFileNoBom "$bundle/Contents/Info.plist" @"
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$projectName</string>
<key>CFBundleIdentifier</key><string>$bundleId</string>
<key>CFBundleName</key><string>$projectName</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>$versionContents</string>
<key>CFBundleShortVersionString</key><string>$versionContents</string>
</dict></plist>
"@
        runNativeCommand codesign @('--force','--sign','-',$bundle) 'Ad hoc signature'
    } else {
        Copy-Item -LiteralPath $apps[0] -Destination $folder
    }
}

$selected = @(selectTargets $PSBoundParameters)
assertBuildTools $selected
syncVersion
foreach ($arch in localArchitectures $selected) {
    Write-Host "=== building $projectName $versionContents $arch ==="
    buildTarget $arch
}
invokeRemoteTargets $selected build
closeOut
