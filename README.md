# OverGit

<p align="center"><strong>OVERGIT</strong></p>
<p align="center">One command. Your development environment.</p>

OverGit is a Windows-first software installer and file downloader. It bootstraps itself without requiring Git, Node.js, or npm.

## Install OverGit

Open PowerShell and run:

```powershell
irm https://raw.githubusercontent.com/zynoveros-web/OverGit/main/setup.ps1 | iex
```

The bootstrapper installs the CLI under `%LOCALAPPDATA%\OverGit`, creates a global `og` command shim, updates the user PATH, and runs a version check.

If `og` is not recognized, close and reopen the terminal.

## Install software

```powershell
og help
og list
og install dotnet
og install git
og install node
og install python
og install vscode
og install 7zip
og doctor
```

### Installer methods

- **.NET SDK:** Microsoft's official `dotnet-install.ps1`, latest LTS channel, installed under the OverGit tools directory with persistent user DOTNET_ROOT and PATH.
- **Git for Windows:** winget when available; otherwise the official Git for Windows GitHub release. The fallback verifies the installer's Authenticode signature before running it.
- **Node.js, Python, VS Code, 7-Zip, PowerShell 7:** Windows Package Manager (winget), using exact package IDs. These packages require Microsoft's App Installer / winget.

After installation, open a new terminal if needed and verify using the program's own version command.

## Download files

```powershell
og download -Url "https://example.com/archive.zip" -Output ".\archive.zip"
```

Optional SHA-256 verification:

```powershell
og download -Url "https://example.com/tool.zip" -Output ".\tool.zip" -Sha256 "PUT_64_HEX_CHARACTERS_HERE"
```

Only HTTP and HTTPS URLs are accepted. HTTPS is recommended. Without a supplied checksum, publisher integrity is not independently verified. Downloaded files are never executed automatically. Existing files are not overwritten unless `-Force` is supplied.

## Diagnostics and logs

```powershell
og doctor
```

Log file: `%LOCALAPPDATA%\OverGit\logs\overgit.log`

## Current scope

OverGit 0.4.0 supports Windows PowerShell 5.1 and PowerShell 7. The package catalog is intentionally explicit: downloading an arbitrary file is supported, but installing arbitrary software requires a trusted source, known installer behavior, and verification. Node.js, Python, VS Code, 7-Zip, and PowerShell 7 currently rely on winget.

A Windows GitHub Actions workflow checks PowerShell syntax and smoke-tests the CLI on every push and pull request. This is not a substitute for testing real software installations on a clean Windows PC.

[Repository](https://github.com/zynoveros-web/OverGit)
