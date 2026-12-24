# OverGit 0.1.0 - standalone Windows developer-tool bootstrapper.
# Requires Windows PowerShell 5.1 only; no Node.js, npm, or Git required.
[CmdletBinding()]
param([Parameter(Position=0)][string]$Command="help",[Parameter(Position=1)][string]$Tool)
$ErrorActionPreference="Stop"
$OverGitVersion="0.1.0"

function Info([string]$m){Write-Host "[OverGit] $m" -ForegroundColor Cyan}
function Good([string]$m){Write-Host "[  OK  ] $m" -ForegroundColor Green}
function Warn([string]$m){Write-Host "[ WARN ] $m" -ForegroundColor Yellow}
function Fail([string]$m){Write-Host "[ FAIL ] $m" -ForegroundColor Red}
function Set-TlsDefaults{try{[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}catch{}}
function Headers{return @{"User-Agent"="OverGit/$OverGitVersion";"Accept"="application/vnd.github+json"}}
function Sha256([string]$Path){return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Assert-Administrator{
 $id=[Security.Principal.WindowsIdentity]::GetCurrent()
 $p=New-Object Security.Principal.WindowsPrincipal($id)
 if(-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw "Administrator rights are required. Re-open PowerShell as Administrator and retry."}
}
function Is-Installed([string]$Name){return [bool](Get-Command $Name -ErrorAction SilentlyContinue)}

function Install-Node{
 Info "Finding the latest Node.js LTS release..."
 $index=Invoke-RestMethod -Uri "https://nodejs.org/dist/index.json" -Headers (Headers)
 $release=$index|Where-Object{$_.lts}|Select-Object -First 1
 if(-not $release){throw "Could not find a current Node.js LTS release."}
 $version=$release.version;$base="https://nodejs.org/dist/$version";$fileName="node-$version-x64.msi"
 $temp=Join-Path ([IO.Path]::GetTempPath()) ("overgit-"+[guid]::NewGuid().ToString("N"))
 New-Item -ItemType Directory -Path $temp -Force|Out-Null
 try{
  $installer=Join-Path $temp $fileName
  Info "Downloading Node.js $version..."
  Invoke-WebRequest -Uri "$base/$fileName" -OutFile $installer -UseBasicParsing
  $manifest=Invoke-WebRequest -Uri "$base/SHASUMS256.txt" -UseBasicParsing
  $line=$manifest.Content -split "\r?\n"|Where-Object{$_ -match "\s+$([regex]::Escape($fileName))$"}|Select-Object -First 1
  if(-not $line){throw "Official Node.js checksum was not found. Refusing to install."}
  $expected=(($line -split "\s+")[0]).ToLowerInvariant()
  if((Sha256 $installer) -ne $expected){throw "Node.js checksum verification failed. Refusing to install."}
  Good "Node.js checksum verified."
  Assert-Administrator
  Info "Installing Node.js $version..."
  $args=@("/i",('"' + $installer + '"'),"/qn","/norestart")
  $proc=Start-Process -FilePath "msiexec.exe" -ArgumentList $args -Wait -PassThru
  if($proc.ExitCode -notin @(0,3010)){throw "Node.js installer failed with exit code $($proc.ExitCode)."}
  Good "Node.js $version installed."
  if($proc.ExitCode -eq 3010){Warn "Windows requested a restart to finish installation."}
 }finally{Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue}
}
function Install-Git{
 Info "Finding the latest Git for Windows release..."
 $release=Invoke-RestMethod -Uri "https://api.github.com/repos/git-for-windows/git/releases/latest" -Headers (Headers)
 $asset=$release.assets|Where-Object{$_.name -match '^Git-.*-64-bit\.exe$'}|Select-Object -First 1
 if(-not $asset){throw "Could not find the 64-bit Git for Windows installer."}
 $temp=Join-Path ([IO.Path]::GetTempPath()) ("overgit-"+[guid]::NewGuid().ToString("N"))
 New-Item -ItemType Directory -Path $temp -Force|Out-Null
 try{
  $installer=Join-Path $temp $asset.name
  Info "Downloading $($asset.name)..."
  Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $installer -UseBasicParsing
  if($asset.digest -and $asset.digest -match '^sha256:([a-fA-F0-9]{64})$'){
   $expected=$Matches[1].ToLowerInvariant()
   if((Sha256 $installer) -ne $expected){throw "Git checksum verification failed. Refusing to install."}
   Good "Git checksum verified."
  }else{Warn "Git release API supplied no SHA-256 digest; using the official release asset."}
  Info "Installing Git for Windows..."
  $proc=Start-Process -FilePath $installer -ArgumentList @("/VERYSILENT","/NORESTART","/SP-","/SUPPRESSMSGBOXES") -Wait -PassThru
  if($proc.ExitCode -ne 0){throw "Git installer failed with exit code $($proc.ExitCode)."}
  Good "Git for Windows installed."
 }finally{Remove-Item -LiteralPath $temp -Recurse -Force -ErrorAction SilentlyContinue}
}
function Install-Tool([string]$Name){
 switch($Name.ToLowerInvariant()){
  "node"{Install-Node}
  "npm"{if(-not(Is-Installed "node")){Info "npm needs Node.js. Installing Node.js LTS...";Install-Node}else{Info "Node.js is already available."};Info "npm is bundled with Node.js. Open a new terminal and run npm --version to verify."}
  "git"{if(Is-Installed "git"){Good "Git is already available."}else{Install-Git}}
  default{throw "Unknown tool '$Name'. Supported tools: node, npm, git."}
 }
}
function Show-Help{
 Write-Host "";Write-Host "OverGit $OverGitVersion" -ForegroundColor Cyan
 Write-Host "A standalone developer-tool installer.";Write-Host ""
 Write-Host "Usage:"
 Write-Host "  .\overgit.ps1 help"
 Write-Host "  .\overgit.ps1 list"
 Write-Host "  .\overgit.ps1 install <tool>"
 Write-Host "  .\overgit.ps1 version";Write-Host ""
 Write-Host "Tools: node, npm, git";Write-Host ""
}
Set-TlsDefaults
try{
 switch($Command.ToLowerInvariant()){
  {$_ -in @("help","--help","-h")}{Show-Help}
  {$_ -in @("version","--version")}{Write-Host "OverGit $OverGitVersion"}
  "list"{
   Write-Host "";Write-Host "Available tools"
   foreach($n in @("node","npm","git")){$s=if(Is-Installed $n){"installed"}else{"not detected"};Write-Host ("  {0,-8} {1}" -f $n,$s)}
   Write-Host "";Write-Host "Note: npm is installed with Node.js."
  }
  "install"{if([string]::IsNullOrWhiteSpace($Tool)){throw "Choose a tool: node, npm, or git."};Install-Tool $Tool;Write-Host "";Good "OverGit finished. Open a new terminal to refresh PATH."}
  default{throw "Unknown command '$Command'. Run '.\overgit.ps1 help'."}
 }
}catch{Fail $_.Exception.Message;exit 1}
