; Installs Microsoft's WebView2, which shows the app's window, on PCs that don't have it.
[Files]
Source: "..\..\src-tauri\target\webView2Setup.exe"; Flags: dontcopy noencryption

[Code]
const
  WebView2Key = 'Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';

function HasWebView2: Boolean;
var
  Value: String;
  Version: Int64;
begin
  Result := (RegQueryStringValue(HKLM32, WebView2Key, 'pv', Value) and StrToVersion(Value, Version) and (Version > 0)) or
            (RegQueryStringValue(HKCU, WebView2Key, 'pv', Value) and StrToVersion(Value, Version) and (Version > 0));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Result := '';
  if HasWebView2 then
    Exit;
  ExtractTemporaryFile('webView2Setup.exe');
  if not Exec(ExpandConstant('{tmp}\webView2Setup.exe'), '/silent /install', '', SW_HIDE, ewWaitUntilTerminated, ResultCode) or not HasWebView2 then
    Result := 'Installing Microsoft Edge WebView2 failed. Install it from https://developer.microsoft.com/microsoft-edge/webview2/ and run setup again.';
end;
