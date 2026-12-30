# Gets Microsoft's installer for WebView2, which installer/project.iss runs on PCs that don't have it.
function prepareWindowsPackage {
    $file = "$repoRoot/src-tauri/target/webView2Setup.exe"
    New-Item -ItemType Directory -Path (Split-Path $file) -Force | Out-Null
    Invoke-WebRequest -Uri 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile $file -TimeoutSec 60
    $signature = Get-AuthenticodeSignature -LiteralPath $file
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch '^CN=Microsoft Corporation, O=Microsoft Corporation,') {
        Remove-Item -LiteralPath $file
        throw 'The downloaded WebView2 setup is not signed by Microsoft.'
    }
}
