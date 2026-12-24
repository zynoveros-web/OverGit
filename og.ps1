# OverGit CLI 0.3.0 - Windows PowerShell 5.1+
[CmdletBinding()]
param([Parameter(Position=0)][string]$Command="help",[Parameter(Position=1)][string]$Package,[string]$Url,[string]$Output,[string]$Sha256,[switch]$Force)
$ErrorActionPreference="Stop"
$script:OGVersion="0.3.0"
$script:OGHome=Join-Path $env:LOCALAPPDATA "OverGit"
$script:OGTools=Join-Path $script:OGHome "tools"
function Say($m){Write-Host "[OverGit] $m" -ForegroundColor Cyan}
function OK($m){Write-Host "[  OK  ] $m" -ForegroundColor Green}
function Warn($m){Write-Host "[ WARN ] $m" -ForegroundColor Yellow}
function Die($m){throw $m}
function Set-TlsDefaults{try{[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}catch{}}
function Set-UserPath([string]$Folder){
 $old=[Environment]::GetEnvironmentVariable("Path","User");$parts=@()
 if($old){$parts=@($old -split ";" | Where-Object {$_})}
 if(-not ($parts | Where-Object {$_.TrimEnd("\") -ieq $Folder.TrimEnd("\")})){
  $parts+=$Folder;[Environment]::SetEnvironmentVariable("Path",($parts -join ";"),"User")
 }
 if(-not (($env:Path -split ";") | Where-Object {$_.TrimEnd("\") -ieq $Folder.TrimEnd("\")})){$env:Path="$Folder;$env:Path"}
}
function Refresh-ProcessPath{
 $machine=[Environment]::GetEnvironmentVariable("Path","Machine")
 $user=[Environment]::GetEnvironmentVariable("Path","User")
 $env:Path=(@($machine,$user) | Where-Object {$_}) -join ";"
}
function Find-Winget{
 $w=Get-Command winget.exe -ErrorAction SilentlyContinue
 if($w){return $w.Source}
 $candidate=Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\winget.exe"
 if(Test-Path $candidate){return $candidate};return $null
}
function Run-Winget([string]$Id){
 $winget=Find-Winget;if(-not $winget){return $false}
 Say "Installing $Id with Windows Package Manager..."
 & $winget install --id $Id --exact --silent --accept-package-agreements --accept-source-agreements
 if($LASTEXITCODE -ne 0){Die "winget failed for $Id (exit code $LASTEXITCODE). Run 'og doctor' and check winget sources."}
 Refresh-ProcessPath
 OK "$Id installed.";return $true
}
function Get-Hash([string]$File){(Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash.ToLowerInvariant()}
function Download-Any{
 if(-not $Url){Die "Usage: og download -Url <https://...> -Output <file> [-Sha256 <64-hex>]"}
 $u=$null
 if(-not [Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$u) -or $u.Scheme -notin @("https","http")){Die "Only absolute HTTP/HTTPS URLs are accepted."}
 if(-not $Output){Die "Choose an output file with -Output."}
 if($Sha256 -and $Sha256 -notmatch '^[a-fA-F0-9]{64}$'){Die "SHA-256 must be 64 hexadecimal characters."}
 if($u.Scheme -eq "http"){Warn "HTTP is not encrypted. HTTPS is strongly recommended."}
 $dest=[IO.Path]::GetFullPath($Output)
 if((Test-Path -LiteralPath $dest) -and -not $Force){Die "File already exists. Add -Force to replace it."}
 $dir=[IO.Path]::GetDirectoryName($dest);if(-not (Test-Path -LiteralPath $dir)){New-Item -ItemType Directory -Path $dir -Force|Out-Null}
 $tmp="$dest.$([guid]::NewGuid().ToString('N')).part"
 try{
  Say "Downloading $($u.Host)..."
  Invoke-WebRequest -Uri $Url -OutFile $tmp -UseBasicParsing -Headers @{"User-Agent"="OverGit/$script:OGVersion"}
  if(-not (Test-Path $tmp) -or (Get-Item $tmp).Length -eq 0){Die "Download was empty."}
  $hash=Get-Hash $tmp
  if($Sha256){if($hash -ne $Sha256.ToLowerInvariant()){Die "SHA-256 mismatch. File rejected."};OK "SHA-256 verified."}else{Warn "No checksum supplied; publisher integrity has not been verified."}
  if(Test-Path $dest){Remove-Item -LiteralPath $dest -Force}
  Move-Item -LiteralPath $tmp -Destination $dest
  OK "Saved $dest";Say "SHA-256: $hash";Say "Downloaded files are never executed automatically."
 }finally{if(Test-Path $tmp){Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue}}
}
function Install-GitDirect{
 Say "winget is unavailable. Using the official Git for Windows release..."
 $headers=@{"User-Agent"="OverGit/$script:OGVersion";"Accept"="application/vnd.github+json"}
 $release=Invoke-RestMethod -Uri "https://api.github.com/repos/git-for-windows/git/releases/latest" -Headers $headers
 $asset=$release.assets | Where-Object {$_.name -match '^Git-.*-64-bit\.exe
 $installDir=Join-Path $script:OGTools "dotnet";New-Item -ItemType Directory -Path $installDir -Force|Out-Null
 $installer=Join-Path $env:TEMP ("og-dotnet-"+[guid]::NewGuid().ToString("N")+".ps1")
 try{
  Say "Fetching Microsoft's official .NET installer..."
  Invoke-WebRequest -Uri "https://dot.net/v1/dotnet-install.ps1" -OutFile $installer -UseBasicParsing
  Say "Installing the latest .NET LTS SDK..."
  & $installer -Channel LTS -InstallDir $installDir
  $dotnet=Join-Path $installDir "dotnet.exe"
  if(-not (Test-Path $dotnet)){Die "Microsoft installer finished but dotnet.exe was not found in $installDir"}
  [Environment]::SetEnvironmentVariable("DOTNET_ROOT",$installDir,"User");$env:DOTNET_ROOT=$installDir
  Set-UserPath $installDir
  OK ".NET SDK installed. dotnet is available now and in future terminals."
  & $dotnet --version
 }finally{Remove-Item $installer -Force -ErrorAction SilentlyContinue}
}
function Install-Package([string]$Name){
 switch($Name.ToLowerInvariant()){
  {$_ -in @("dotnet","dotnet-sdk",".net",".net-sdk")} {Install-DotNet;return}
  "git" {if(Run-Winget "Git.Git"){return};Install-GitDirect;return}
  {$_ -in @("node","nodejs")} {if(Run-Winget "OpenJS.NodeJS.LTS"){return};Die "Node.js requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("python","python3")} {if(Run-Winget "Python.Python.3.14"){return};Die "Python requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("vscode","code","visual-studio-code")} {if(Run-Winget "Microsoft.VisualStudioCode"){return};Die "VS Code requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("7zip","7-zip")} {if(Run-Winget "7zip.7zip"){return};Die "7-Zip requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("powershell","pwsh")} {if(Run-Winget "Microsoft.PowerShell"){return};Die "PowerShell requires winget."}
  default {Die "Unknown package '$Name'. Run 'og list'. For arbitrary files use 'og download'."}
 }
}
function Show-Help{
 Write-Host "";Write-Host "  OVERGIT  $script:OGVersion" -ForegroundColor White
 Write-Host "  One command. Your development environment." -ForegroundColor DarkGray;Write-Host ""
 Write-Host "  og install <package>       Install software"
 Write-Host "  og list                    Show supported packages"
 Write-Host "  og download -Url <url> -Output <file> [-Sha256 <hash>] [-Force]"
 Write-Host "  og doctor                  Diagnose PATH and installed commands"
 Write-Host "  og version                 Show version";Write-Host ""
}
function Show-Doctor{
 Say "PowerShell: $($PSVersionTable.PSVersion)";Say "OverGit home: $script:OGHome"
 foreach($c in @("dotnet","git","node","python","code","winget")){
  $found=Get-Command $c -ErrorAction SilentlyContinue
  if($found){OK "$c -> $($found.Source)"}else{Warn "$c not found on PATH"}
 }
}
Set-TlsDefaults
try{
 switch($Command.ToLowerInvariant()){
  {$_ -in @("help","-h","--help")} {Show-Help}
  {$_ -in @("version","--version")} {Write-Host "OverGit $script:OGVersion"}
  "list"{
   Write-Host "";Write-Host "Supported packages" -ForegroundColor White
   foreach($p in @(@("dotnet","Microsoft .NET SDK (LTS)"),@("git","Git for Windows"),@("node","Node.js LTS"),@("python","Python 3.14"),@("vscode","Visual Studio Code"),@("7zip","7-Zip"),@("powershell","PowerShell 7"))){Write-Host ("  {0,-12} {1}" -f $p[0],$p[1])}
   Write-Host "";Write-Host "Use: og install <package>"
  }
  "install" {if(-not $Package){Die "Usage: og install <package>"};Install-Package $Package}
  "download" {Download-Any}
  "doctor" {Show-Doctor}
  default {Die "Unknown command '$Command'. Run 'og help'."}
 }
}catch{Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red;exit 1}
} | Select-Object -First 1
 if(-not $asset){Die "GitHub did not publish a 64-bit Git installer asset."}
 $temp=Join-Path $env:TEMP ("og-git-"+[guid]::NewGuid().ToString("N")+".exe")
 try{
  Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $temp -UseBasicParsing -Headers @{"User-Agent"="OverGit/$script:OGVersion"}
  if($asset.digest -and $asset.digest -match '^sha256:([a-fA-F0-9]{64})
 $installDir=Join-Path $script:OGTools "dotnet";New-Item -ItemType Directory -Path $installDir -Force|Out-Null
 $installer=Join-Path $env:TEMP ("og-dotnet-"+[guid]::NewGuid().ToString("N")+".ps1")
 try{
  Say "Fetching Microsoft's official .NET installer..."
  Invoke-WebRequest -Uri "https://dot.net/v1/dotnet-install.ps1" -OutFile $installer -UseBasicParsing
  Say "Installing the latest .NET LTS SDK..."
  & $installer -Channel LTS -InstallDir $installDir
  $dotnet=Join-Path $installDir "dotnet.exe"
  if(-not (Test-Path $dotnet)){Die "Microsoft installer finished but dotnet.exe was not found in $installDir"}
  [Environment]::SetEnvironmentVariable("DOTNET_ROOT",$installDir,"User");$env:DOTNET_ROOT=$installDir
  Set-UserPath $installDir
  OK ".NET SDK installed. dotnet is available now and in future terminals."
  & $dotnet --version
 }finally{Remove-Item $installer -Force -ErrorAction SilentlyContinue}
}
function Install-Package([string]$Name){
 switch($Name.ToLowerInvariant()){
  {$_ -in @("dotnet","dotnet-sdk",".net",".net-sdk")} {Install-DotNet;return}
  "git" {if(Run-Winget "Git.Git"){return};Die "Git requires winget. Install Microsoft's App Installer, then retry 'og install git'."}
  {$_ -in @("node","nodejs")} {if(Run-Winget "OpenJS.NodeJS.LTS"){return};Die "Node.js requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("python","python3")} {if(Run-Winget "Python.Python.3.14"){return};Die "Python requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("vscode","code","visual-studio-code")} {if(Run-Winget "Microsoft.VisualStudioCode"){return};Die "VS Code requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("7zip","7-zip")} {if(Run-Winget "7zip.7zip"){return};Die "7-Zip requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("powershell","pwsh")} {if(Run-Winget "Microsoft.PowerShell"){return};Die "PowerShell requires winget."}
  default {Die "Unknown package '$Name'. Run 'og list'. For arbitrary files use 'og download'."}
 }
}
function Show-Help{
 Write-Host "";Write-Host "  OVERGIT  $script:OGVersion" -ForegroundColor White
 Write-Host "  One command. Your development environment." -ForegroundColor DarkGray;Write-Host ""
 Write-Host "  og install <package>       Install software"
 Write-Host "  og list                    Show supported packages"
 Write-Host "  og download -Url <url> -Output <file> [-Sha256 <hash>] [-Force]"
 Write-Host "  og doctor                  Diagnose PATH and installed commands"
 Write-Host "  og version                 Show version";Write-Host ""
}
function Show-Doctor{
 Say "PowerShell: $($PSVersionTable.PSVersion)";Say "OverGit home: $script:OGHome"
 foreach($c in @("dotnet","git","node","python","code","winget")){
  $found=Get-Command $c -ErrorAction SilentlyContinue
  if($found){OK "$c -> $($found.Source)"}else{Warn "$c not found on PATH"}
 }
}
Set-TlsDefaults
try{
 switch($Command.ToLowerInvariant()){
  {$_ -in @("help","-h","--help")} {Show-Help}
  {$_ -in @("version","--version")} {Write-Host "OverGit $script:OGVersion"}
  "list"{
   Write-Host "";Write-Host "Supported packages" -ForegroundColor White
   foreach($p in @(@("dotnet","Microsoft .NET SDK (LTS)"),@("git","Git for Windows"),@("node","Node.js LTS"),@("python","Python 3.14"),@("vscode","Visual Studio Code"),@("7zip","7-Zip"),@("powershell","PowerShell 7"))){Write-Host ("  {0,-12} {1}" -f $p[0],$p[1])}
   Write-Host "";Write-Host "Use: og install <package>"
  }
  "install" {if(-not $Package){Die "Usage: og install <package>"};Install-Package $Package}
  "download" {Download-Any}
  "doctor" {Show-Doctor}
  default {Die "Unknown command '$Command'. Run 'og help'."}
 }
}catch{Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red;exit 1}
){
   if((Get-Hash $temp) -ne $Matches[1].ToLowerInvariant()){Die "Git installer SHA-256 mismatch. Refusing to run it."}
   OK "Git installer checksum verified."
  }else{Warn "GitHub release did not provide a checksum; verify the official release before proceeding."}
  Say "Running the official silent Git installer..."
  $p=Start-Process -FilePath $temp -ArgumentList @("/VERYSILENT","/NORESTART","/NOCANCEL","/SP-","/CLOSEAPPLICATIONS","/RESTARTAPPLICATIONS") -Wait -PassThru
  if($p.ExitCode -ne 0){Die "Git setup failed with exit code $($p.ExitCode)."}
  $gitCmd=Join-Path $env:ProgramFiles "Git\cmd"
  if(Test-Path $gitCmd){Set-UserPath $gitCmd}
  Refresh-ProcessPath
  if(-not (Get-Command git -ErrorAction SilentlyContinue)){Warn "Git installed, but this terminal may need reopening to see git.exe."}
  else{& git --version}
  OK "Git installation finished."
 }finally{if(Test-Path $temp){Remove-Item $temp -Force -ErrorAction SilentlyContinue}}
}
function Install-DotNet{
 $installDir=Join-Path $script:OGTools "dotnet";New-Item -ItemType Directory -Path $installDir -Force|Out-Null
 $installer=Join-Path $env:TEMP ("og-dotnet-"+[guid]::NewGuid().ToString("N")+".ps1")
 try{
  Say "Fetching Microsoft's official .NET installer..."
  Invoke-WebRequest -Uri "https://dot.net/v1/dotnet-install.ps1" -OutFile $installer -UseBasicParsing
  Say "Installing the latest .NET LTS SDK..."
  & $installer -Channel LTS -InstallDir $installDir
  $dotnet=Join-Path $installDir "dotnet.exe"
  if(-not (Test-Path $dotnet)){Die "Microsoft installer finished but dotnet.exe was not found in $installDir"}
  [Environment]::SetEnvironmentVariable("DOTNET_ROOT",$installDir,"User");$env:DOTNET_ROOT=$installDir
  Set-UserPath $installDir
  OK ".NET SDK installed. dotnet is available now and in future terminals."
  & $dotnet --version
 }finally{Remove-Item $installer -Force -ErrorAction SilentlyContinue}
}
function Install-Package([string]$Name){
 switch($Name.ToLowerInvariant()){
  {$_ -in @("dotnet","dotnet-sdk",".net",".net-sdk")} {Install-DotNet;return}
  "git" {if(Run-Winget "Git.Git"){return};Die "Git requires winget. Install Microsoft's App Installer, then retry 'og install git'."}
  {$_ -in @("node","nodejs")} {if(Run-Winget "OpenJS.NodeJS.LTS"){return};Die "Node.js requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("python","python3")} {if(Run-Winget "Python.Python.3.14"){return};Die "Python requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("vscode","code","visual-studio-code")} {if(Run-Winget "Microsoft.VisualStudioCode"){return};Die "VS Code requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("7zip","7-zip")} {if(Run-Winget "7zip.7zip"){return};Die "7-Zip requires winget. Install Microsoft's App Installer, then retry."}
  {$_ -in @("powershell","pwsh")} {if(Run-Winget "Microsoft.PowerShell"){return};Die "PowerShell requires winget."}
  default {Die "Unknown package '$Name'. Run 'og list'. For arbitrary files use 'og download'."}
 }
}
function Show-Help{
 Write-Host "";Write-Host "  OVERGIT  $script:OGVersion" -ForegroundColor White
 Write-Host "  One command. Your development environment." -ForegroundColor DarkGray;Write-Host ""
 Write-Host "  og install <package>       Install software"
 Write-Host "  og list                    Show supported packages"
 Write-Host "  og download -Url <url> -Output <file> [-Sha256 <hash>] [-Force]"
 Write-Host "  og doctor                  Diagnose PATH and installed commands"
 Write-Host "  og version                 Show version";Write-Host ""
}
function Show-Doctor{
 Say "PowerShell: $($PSVersionTable.PSVersion)";Say "OverGit home: $script:OGHome"
 foreach($c in @("dotnet","git","node","python","code","winget")){
  $found=Get-Command $c -ErrorAction SilentlyContinue
  if($found){OK "$c -> $($found.Source)"}else{Warn "$c not found on PATH"}
 }
}
Set-TlsDefaults
try{
 switch($Command.ToLowerInvariant()){
  {$_ -in @("help","-h","--help")} {Show-Help}
  {$_ -in @("version","--version")} {Write-Host "OverGit $script:OGVersion"}
  "list"{
   Write-Host "";Write-Host "Supported packages" -ForegroundColor White
   foreach($p in @(@("dotnet","Microsoft .NET SDK (LTS)"),@("git","Git for Windows"),@("node","Node.js LTS"),@("python","Python 3.14"),@("vscode","Visual Studio Code"),@("7zip","7-Zip"),@("powershell","PowerShell 7"))){Write-Host ("  {0,-12} {1}" -f $p[0],$p[1])}
   Write-Host "";Write-Host "Use: og install <package>"
  }
  "install" {if(-not $Package){Die "Usage: og install <package>"};Install-Package $Package}
  "download" {Download-Any}
  "doctor" {Show-Doctor}
  default {Die "Unknown command '$Command'. Run 'og help'."}
 }
}catch{Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red;exit 1}
