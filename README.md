# OverGit

<p align="center">
  <img src="assets/overgit-icon.svg" alt="OverGit OG logo" width="160">
</p>
<p align="center"><strong>Download. Install. More.</strong></p>

OverGit is a standalone Windows installer and file downloader. It starts with built-in Windows PowerShell 5.1, so it does not require Node.js, npm, Git, or another package manager to run.

## Quick start

Download `overgit.ps1`, open PowerShell in its folder, and run:

```powershell
.\overgit.ps1 help
.\overgit.ps1 list
.\overgit.ps1 install node
.\overgit.ps1 install git
```

## Download a file from a URL

```powershell
.\overgit.ps1 download -Url "https://example.com/archive.zip" -OutputPath ".\archive.zip"
```

Verify a publisher-provided SHA-256 checksum:

```powershell
.\overgit.ps1 download -Url "https://example.com/tool.zip" -OutputPath ".\tool.zip" -Sha256 "64_HEX_CHARACTERS_HERE"
```

Use `-Force` only when you intentionally want to replace an existing destination file. OverGit downloads to a temporary file first, checks it, and then moves it into place. It never runs arbitrary downloaded files automatically.

**Security:** HTTPS is recommended. HTTP URLs are allowed but produce a warning because they do not protect the download from modification in transit. If no checksum is supplied, OverGit reports that integrity was not independently verified.

## Install developer tools

| Command | Description |
| --- | --- |
| `.\overgit.ps1 install node` | Install latest Node.js LTS |
| `.\overgit.ps1 install npm` | Ensure Node.js is installed (npm is bundled) |
| `.\overgit.ps1 install git` | Install Git for Windows |
| `.\overgit.ps1 download ...` | Download a file from an HTTP(S) URL |

Node.js downloads are checked against the official SHA-256 manifest. Git downloads are checked against the SHA-256 digest returned by GitHub's release API when available. Machine-wide installers may require administrator rights.

## Current scope

OverGit 0.2.0 is Windows-first. A graphical app, signed catalog, version pinning, upgrades, uninstall, resumable downloads, and Linux/macOS support are future milestones. This release has not yet been runtime-tested on Windows; review the script before running it.

[GitHub repository](https://github.com/zynoveros-web/OverGit)
