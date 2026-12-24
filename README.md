# OverGit

<p align="center">
  <img src="assets/overgit-icon.svg" alt="OverGit OG logo" width="160">
</p>

<p align="center"><strong>One installer. A universe of tools.</strong></p>

OverGit bootstraps developer tools directly from official distribution sources. The first release targets Windows and runs on built-in Windows PowerShell 5.1. It does not require Node.js, npm, Git, or a third-party package manager to run.

## Requirements
- Windows 10 or later
- Windows PowerShell 5.1
- Internet connection
- Administrator rights for machine-wide installers such as the Node.js MSI

## Quick start

Download overgit.ps1, open PowerShell in its folder, and run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\overgit.ps1 help
powershell -NoProfile -ExecutionPolicy Bypass -File .\overgit.ps1 list
powershell -NoProfile -ExecutionPolicy Bypass -File .\overgit.ps1 install node
powershell -NoProfile -ExecutionPolicy Bypass -File .\overgit.ps1 install npm
powershell -NoProfile -ExecutionPolicy Bypass -File .\overgit.ps1 install git
```

OverGit downloads from official Node.js and Git for Windows endpoints. It verifies SHA-256 checksums when publisher metadata is available and runs installers quietly.

**npm note:** npm is distributed with Node.js. The npm install command ensures Node.js LTS is installed, which includes npm. npm cannot run without the Node.js runtime.

Open a new terminal after installation to refresh PATH. Verify with node --version, npm --version, and git --version.

## Commands

| Command | Description |
| --- | --- |
| help | Show usage |
| list | List supported tools and detected status |
| install <tool> | Download and install a tool |
| version | Show OverGit version |

Supported in 0.1.0: node, npm, git.

## Security
- Downloads use official publisher-controlled endpoints.
- Node.js downloads are checked against the official SHA-256 manifest.
- Git downloads are checked against the SHA-256 digest returned by GitHub's official release API when available.
- OverGit does not execute arbitrary package scripts or accept user-provided download URLs.
- Review source code before running it.

## Current scope

OverGit 0.1.0 is a Windows-first bootstrapper, not yet a universal package manager. Linux/macOS support, pinned versions, uninstall, upgrade, and a larger verified catalog are planned.

[GitHub repository](https://github.com/zynoveros-web/OverGit)
