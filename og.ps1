# OverGit 0.3.1 - Windows PowerShell 5.1
[CmdletBinding()]
param(
 [Parameter(Position=0)][string]$Command = "help",
 [Parameter(Position=1)][string]$Package,
 [string]$Url, [string]$Output, [string]$Sha256, [switch]$Force
)
$ErrorActionPreference = "Stop"
$script:OGVersion = "0.3.1"
$script:OGHome = Join-Path $env:LOCALAPPDATA "OverGit"
$script:OGTools = Join-Path $script:OGHome "tools"
function Say([string]$Message) { Write-Host "[OverGit] $Message" -ForegroundColor Cyan }
function Good([string]$Message) { Write-Host "[  OK  ] $Message" -ForegroundColor Green }
function Warn([string]$Message) { Write-Host "[ WARN ] $Message" -ForegroundColor Yellow }
function Fail([string]$Message) { throw $Message }
function SetTls { try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {} }
function RefreshPath {
 $machine = [Environment]::GetEnvironmentVariable("Path","Machine")
 $user = [Environment]::GetEnvironmentVariable("Path","User")
 $env:Path = (@($machine,$user) | Where-Object { $_ }) -join ";"
}
function AddUserPath([string]$Folder) {
 $old = [Environment]::GetEnvironmentVariable("Path","User")
 $items = @(); if ($old) { $items = @($old -split ";" | Where-Object { $_ }) }
 $exists = $false; foreach ($item in $items) { if ($item.TrimEnd("\") -ieq $Folder.TrimEnd("\")) { $exists = $true } }
 if (-not $exists) { $items += $Folder; [Environment]::SetEnvironmentVariable("Path",($items -join ";"),"User") }
 RefreshPath
}
function GetWinget {
 $cmd = Get-Command winget.exe -ErrorAction SilentlyContinue
 if ($cmd) { return $cmd.Source }
 $path = Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\winget.exe"
 if (Test-Path -LiteralPath $path) { return $path }
 return $null
}
function InstallWingetPackage([string]$Id) {
 $winget = GetWinget
 if (-not $winget) { Fail "winget is not installed. Install Microsoft App Installer from the Microsoft Store, then retry." }
 Say "Installing $Id with Windows Package Manager..."
 & $winget install --id $Id --exact --silent --accept-package-agreements --accept-source-agreements
 if ($LASTEXITCODE -ne 0) { Fail "winget failed with exit code $LASTEXITCODE. Run og doctor for diagnostics." }
 RefreshPath
 Good "$Id installation completed."
}
function InstallDotNet {
 $dir = Join-Path $script:OGTools "dotnet"
 New-Item -ItemType Directory -Path $dir -Force | Out-Null
 $installer = Join-Path $env:TEMP ("og-dotnet-" + [guid]::NewGuid().ToString("N") + ".ps1")
 try {
  Say "Downloading Microsoft dotnet-install script..."
  Invoke-WebRequest -Uri "https://dot.net/v1/dotnet-install.ps1" -OutFile $installer -UseBasicParsing
  Say "Installing latest .NET LTS SDK..."
  & $installer -Channel LTS -InstallDir $dir
  $exe = Join-Path $dir "dotnet.exe"
  if (-not (Test-Path -LiteralPath $exe)) { Fail "The .NET installer finished but dotnet.exe was not found." }
  [Environment]::SetEnvironmentVariable("DOTNET_ROOT",$dir,"User")
  $env:DOTNET_ROOT = $dir
  AddUserPath $dir
  Good ".NET SDK installed."
  & $exe --version
 } finally { if (Test-Path -LiteralPath $installer) { Remove-Item -LiteralPath $installer -Force -ErrorAction SilentlyContinue } }
}
function InstallPackage([string]$Name) {
 switch ($Name.ToLowerInvariant()) {
  { $_ -in @("dotnet","dotnet-sdk","net","net-sdk") } { InstallDotNet; break }
  "git" { InstallWingetPackage "Git.Git"; break }
  { $_ -in @("node","nodejs") } { InstallWingetPackage "OpenJS.NodeJS.LTS"; break }
  { $_ -in @("python","python3") } { InstallWingetPackage "Python.Python.3.14"; break }
  { $_ -in @("vscode","code","visual-studio-code") } { InstallWingetPackage "Microsoft.VisualStudioCode"; break }
  { $_ -in @("7zip","7-zip") } { InstallWingetPackage "7zip.7zip"; break }
  { $_ -in @("powershell","pwsh") } { InstallWingetPackage "Microsoft.PowerShell"; break }
  default { Fail "Unknown package. Run og list to see supported packages." }
 }
}
function DownloadFile {
 if (-not $Url) { Fail "Use: og download -Url URL -Output FILE" }
 if (-not $Output) { Fail "Choose a destination with -Output." }
 $uri = $null
 if (-not [Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$uri)) { Fail "Invalid URL." }
 if ($uri.Scheme -notin @("https","http")) { Fail "Only HTTP and HTTPS URLs are supported." }
 if ($Sha256 -and $Sha256 -notmatch "^[a-fA-F0-9]{64}$") { Fail "SHA256 must be exactly 64 hexadecimal characters." }
 $dest = [IO.Path]::GetFullPath($Output)
 if ((Test-Path -LiteralPath $dest) -and -not $Force) { Fail "File exists. Use -Force to replace it." }
 $parent = [IO.Path]::GetDirectoryName($dest)
 if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
 $temp = $dest + "." + [guid]::NewGuid().ToString("N") + ".part"
 try {
  Say "Downloading from $($uri.Host)..."
  Invoke-WebRequest -Uri $Url -OutFile $temp -UseBasicParsing
  if (-not (Test-Path -LiteralPath $temp) -or (Get-Item -LiteralPath $temp).Length -eq 0) { Fail "Downloaded file is empty." }
  $hash = (Get-FileHash -LiteralPath $temp -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($Sha256) { if ($hash -ne $Sha256.ToLowerInvariant()) { Fail "SHA256 verification failed." }; Good "SHA256 verified." } else { Warn "No checksum supplied; publisher integrity is not verified." }
  if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Force }
  Move-Item -LiteralPath $temp -Destination $dest
  Good "Saved $dest"
 } finally { if (Test-Path -LiteralPath $temp) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue } }
}
function ShowHelp {
 Write-Host ""
 Write-Host "OVERGIT $script:OGVersion" -ForegroundColor White
 Write-Host "og install PACKAGE       Install supported software"
 Write-Host "og list                  Show supported packages"
 Write-Host "og download              Download a file from HTTP or HTTPS"
 Write-Host "og doctor                Check installation and PATH"
 Write-Host "og version               Show version"
 Write-Host ""
}
function ShowList {
 $items = @(
  [pscustomobject]@{Name="dotnet";Description=".NET SDK LTS"},
  [pscustomobject]@{Name="git";Description="Git for Windows"},
  [pscustomobject]@{Name="node";Description="Node.js LTS"},
  [pscustomobject]@{Name="python";Description="Python"},
  [pscustomobject]@{Name="vscode";Description="Visual Studio Code"},
  [pscustomobject]@{Name="7zip";Description="7-Zip"},
  [pscustomobject]@{Name="powershell";Description="PowerShell 7"}
 )
 foreach ($item in $items) { Write-Host ("{0,-12} {1}" -f $item.Name,$item.Description) }
}
function ShowDoctor {
 Write-Host "PowerShell: $($PSVersionTable.PSVersion)"
 Write-Host "OverGit home: $script:OGHome"
 foreach ($name in @("dotnet","git","node","python","code","winget")) {
  $found = Get-Command $name -ErrorAction SilentlyContinue
  if ($found) { Good "$name found: $($found.Source)" } else { Warn "$name not found on PATH" }
 }
}
SetTls
try {
 switch ($Command.ToLowerInvariant()) {
  { $_ -in @("help","-h","--help") } { ShowHelp; break }
  { $_ -in @("version","--version") } { Write-Host "OverGit $script:OGVersion"; break }
  "list" { ShowList; break }
  "install" { if (-not $Package) { Fail "Choose a package name after install." }; InstallPackage $Package; break }
  "download" { DownloadFile; break }
  "doctor" { ShowDoctor; break }
  default { Fail "Unknown command. Run og help." }
 }
} catch { Write-Host ("[ERROR] " + $_.Exception.Message) -ForegroundColor Red; exit 1 }
