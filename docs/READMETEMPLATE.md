# {{projectName}}

<img src="./res/icon/icon256.png" align="left" width="160">{{oneLineDescription}}

{{shortParagraph}}



<br><br><br>

## Downloads

### Windows

<!-- Quick Reference -->
<table border="0">
<tbody>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_windows-x64_installer.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winX64InstallerExe.svg" width="180" height="auto" alt="Windows x64 installer"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_windows-arm64_installer.exe"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winArm64InstallerExe.svg" width="180" height="auto" alt="Windows arm64 installer"/></a></td>
</tr>
<tr>
<td valign="top"><a href="https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_windows-x64_portable.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winX64PortableZip.svg" width="180" height="auto" alt="Windows x64 portable ZIP"/></a></td>
<td valign="top"><a href="https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_windows-arm64_portable.zip"><img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/winArm64PortableZip.svg" width="180" height="auto" alt="Windows arm64 portable ZIP"/></a></td>
</tr>
</tbody>
</table>
<!-- End Quick Reference -->

### macOS

<table border="0"><tbody><tr>
<td align="center" valign="top">
<a href="https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_macos-x64.app.zip">
<img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/appleIntel.svg" width="180" height="auto" alt="macOS Intel ZIP"/></a></td>
<td align="center" valign="top">
<a href="https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_macos-arm64.app.zip">
<img src="https://raw.githubusercontent.com/fosterbarnes/res/main/btn/appleArm.svg" width="180" height="auto" alt="macOS Apple Silicon ZIP"/></a></td>
</tr></tbody></table>

### Debian Linux (Debian 12-13, Ubuntu 24.04-26.04)

<details>
<summary>[Click to Expand]</summary>

#### Install dependencies:

Add the Microsoft package signing key and package repository, then install the .NET 10 runtime:

```bash
wget https://packages.microsoft.com/config/debian/13/packages-microsoft-prod.deb -O packages-microsoft-prod.deb
sudo dpkg -i packages-microsoft-prod.deb
rm packages-microsoft-prod.deb
sudo apt-get update && sudo apt-get install -y dotnet-runtime-10.0
```

Reference: [.NET 10 runtime](https://learn.microsoft.com/en-us/dotnet/core/install/linux-debian)

#### Install {{projectName}}:

amd64:

```bash
wget https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_debian-amd64.deb
sudo apt install ./{{projectName}}_v{{version}}_debian-amd64.deb
```

arm64:

```bash
wget https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_debian-arm64.deb
sudo apt install ./{{projectName}}_v{{version}}_debian-arm64.deb
```
</details>

### Fedora Linux (Fedora 43-44)

<details>
<summary>[Click to Expand]</summary>

#### Install dependencies:

Install the .NET 10 runtime from the Fedora repos:

```bash
sudo dnf install -y dotnet-runtime-10.0
```

Reference: [.NET 10 runtime](https://learn.microsoft.com/en-us/dotnet/core/install/linux-fedora)

#### Install {{projectName}}:

amd64:

```bash
wget https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_fedora-amd64.rpm
sudo dnf install ./{{projectName}}_v{{version}}_fedora-amd64.rpm
```

arm64:

```bash
wget https://github.com/fosterbarnes/{{projectName}}/releases/download/v{{version}}/{{projectName}}_v{{version}}_fedora-arm64.rpm
sudo dnf install ./{{projectName}}_v{{version}}_fedora-arm64.rpm
```
</details>

## Tabs

<details>
<summary>[Click to Expand]</summary>

| <h3>{{tab1Name}}</h3> |
|:---:|
| ![{{tab1Name}}](./res/scr/1.png) |

| <h3>{{tab2Name}}</h3> |
|:---:|
| ![{{tab2Name}}](./res/scr/2.png) |

| <h3>{{tab3Name}}</h3> |
|:---:|
| ![{{tab3Name}}](./res/scr/3.png) |

</details>

## App Themes

<details>
<summary>[Click to Expand]</summary>

| <h3>Light</h3> |
|:---:|
| ![Light](./res/scr/4.png) |

| <h3>Dark</h3> |
|:---:|
| ![Dark](./res/scr/5.png) |

</details>

## Compatibility

| Platform | Architecture |
|----------|--------------|
| Windows 10 | x64, arm64 |
| Windows 11 | x64, arm64 |
| macOS | x64, arm64 |
| Debian Linux | x64, arm64 |
| Fedora Linux | x64, arm64 |
