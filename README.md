# OverGit

<p align="center"><strong>OVERGIT</strong></p>
<p align="center">One command. Your development environment.</p>

OverGit is a Windows-first package installer front end. It can install packages from multiple package catalogs without requiring Git, Node.js, or npm to bootstrap OverGit itself.

## Install OverGit

Open PowerShell:

```powershell
irm https://raw.githubusercontent.com/zynoveros-web/OverGit/main/setup.ps1 | iex
```

The bootstrapper installs the CLI under `%LOCALAPPDATA%\OverGit`, creates the global `og` command, and updates the user PATH. Reopen the terminal if `og` is not recognized.

## Install packages

```powershell
og search firefox
og install Firefox
og install Google.Chrome
og install Microsoft.VisualStudioCode
og install 7zip.7zip
og install dotnet
og install git
og doctor
```

OverGit accepts either a package ID (for example `Google.Chrome`) or an exact package name (for example `Firefox`). Unknown names are no longer rejected by a hard-coded allowlist.

### Package sources

OverGit can use these package managers when they are installed:

| Source | Command | Notes |
|---|---|---|
| Windows Package Manager | `winget` | Preferred default; broad Windows catalog |
| Chocolatey | `choco` | Uses existing Chocolatey installation |
| Scoop | `scoop` | Uses existing Scoop installation |

Choose a source explicitly:

```powershell
og install Firefox -Source winget
og install git -Source choco
og install ripgrep -Source scoop
```

Without `-Source`, OverGit tries available package managers in this order: winget, Chocolatey, then Scoop. A failed source is logged and the next available source is tried. OverGit does not silently install another package manager on your behalf.

Built-in shortcuts remain for .NET, Git, Node.js, Python, VS Code, 7-Zip, and PowerShell 7. .NET uses Microsoft's official LTS installer; Git uses winget or a signed official Git for Windows installer.

## Search the catalog

```powershell
og search firefox
```

Search currently queries the winget catalog. Use the exact package ID from the results for the most reliable install.

## Download files

```powershell
og download -Url "https://example.com/archive.zip" -Output ".\archive.zip"
```

Optional SHA-256 verification:

```powershell
og download -Url "https://example.com/tool.zip" -Output ".\tool.zip" -Sha256 "PUT_64_HEX_CHARACTERS_HERE"
```

Only HTTP and HTTPS are accepted. Downloads are never executed automatically. Existing files are not overwritten unless `-Force` is supplied.

## Diagnostics

```powershell
og doctor
```

Log: `%LOCALAPPDATA%\OverGit\logs\overgit.log`

## Scope and safety

"Any package" means any compatible package available through a supported package manager—not literally every app or every operating system. Package availability, architecture, licensing, administrator rights, and publisher installer behavior still apply. OverGit does not bypass publisher checks or execute arbitrary downloads automatically.

OverGit 0.5.0 supports Windows PowerShell 5.1 and PowerShell 7. The Windows Actions workflow parses scripts and smoke-tests core commands on every push and pull request.

[Repository](https://github.com/zynoveros-web/OverGit)
