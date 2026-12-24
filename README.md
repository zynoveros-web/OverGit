# OverGit

<p align="center"><img src="assets/overgit-icon.svg" alt="OverGit OG logo" width="140"></p>
<p align="center"><strong>One command. Your development environment.</strong></p>

OverGit is a Windows command-line installer. Install it once, then use `og` from PowerShell or Command Prompt. It does not need Node.js, npm, or Git to bootstrap itself.

## 1. Install OverGit (one time)

Open PowerShell and paste:

```powershell
irm https://raw.githubusercontent.com/zynoveros-web/OverGit/main/setup.ps1 | iex
```

This installs OverGit under `%LOCALAPPDATA%\OverGit`, creates the `og` command, and adds its bin folder to your user PATH. Open a new terminal if PATH has not refreshed.

## 2. Install software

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

- **.NET:** Microsoft official `dotnet-install.ps1`, latest LTS SDK, with persistent user DOTNET_ROOT and PATH.
- **Git:** winget when available, otherwise the official Git for Windows release installer. **Node.js, Python, VS Code, 7-Zip, PowerShell:** Windows Package Manager (winget), using exact package IDs and silent installs. Install Microsoft's App Installer if winget is unavailable for these packages.

After installing, open a new terminal and verify with `dotnet --version`, `git --version`, `node --version`, or `python --version`.

## 3. Download any file

```powershell
og download -Url "https://example.com/archive.zip" -Output ".\archive.zip"
```

Optional checksum:

```powershell
og download -Url "https://example.com/tool.zip" -Output ".\tool.zip" -Sha256 "64_HEX_CHARACTERS_HERE"
```

HTTPS is recommended. Without a checksum, publisher integrity is not independently verified. Downloads are never automatically executed. Existing files are not overwritten unless `-Force` is supplied.

## Commands

| Command | Purpose |
|---|---|
| `og install <package>` | Install a supported package |
| `og list` | List supported packages |
| `og download ...` | Download a file |
| `og doctor` | Diagnose PATH and installed commands |
| `og version` | Show version |

## Current limitations

OverGit 0.3.1 is Windows-first. The package catalog is explicit: arbitrary URLs can be downloaded, but software installation requires a trusted package source and known installer method. Most catalog packages currently use winget; .NET uses Microsoft's official installer script. This release has not yet been runtime-tested on Windows, so it needs testing on clean Windows 10/11 machines before being called production-ready.

[Repository](https://github.com/zynoveros-web/OverGit)
