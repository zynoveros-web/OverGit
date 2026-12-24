# OverGit 0.2.0 - standalone Windows installer and verified file downloader.
# Requires built-in Windows PowerShell 5.1; no Node.js, npm, or Git required.
[CmdletBinding()]
param(
 [Parameter(Position=0)][string]$Command="help",
 [Parameter(Position=1)][string]$Tool,
 [string]$Url,
 [string]$OutputPath,
 [string]$Sha256,
 [switch]$Force
)
$ErrorActionPreference="Stop"
$OverGitVersion="0.2.0"

function Info([string]$m){Write-Host "[OverGit] $m" -ForegroundColor Cyan}
function Good([string]$m){Write-Host "[  OK  ] $m" -ForegroundColor Green}
function Warn([string]$m){Write-Host "[ WARN ] $m" -ForegroundColor Yellow}
function Fail([string]$m){Write-Host "[ FAIL ] $m" -ForegroundColor Red}
function Set-TlsDefaults{try{[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}catch{}}
function Headers{return @{"User-Agent"="OverGit/$OverGitVersion";"Accept"="application/vnd.github+json"}}
function Get-Sha256([string]$Path){return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Assert-Administrator{
 $id=[Security.Principal.WindowsIdentity]::GetCurrent()
 $p=New-Object Security.Principal.WindowsPrincipal($id)
 if(-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw "Administrator rights are required. Re-open PowerShell as Administrator and retry."}
}
function Is-Installed([string]$Name){return [bool](Get-Command $Name -ErrorAction SilentlyContinue)}

function Download-File{
 if([string]::IsNullOrWhiteSpace($Url)){throw "A URL is required. Example: .\overgit.ps1 download -Url https://example.com/file.zip -OutputPath .\file.zip"}
 if([string]::IsNullOrWhiteSpace($OutputPath)){throw "An output path is required. Use -OutputPath <file>."}
 $parsed=$null
 if(-not [Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$parsed)){throw "The URL is not a valid absolute URL."}
 if($parsed.Scheme -notin @("https","http")){throw "Only HTTP and HTTPS download URLs are supported."}
 if($parsed.Scheme -eq "http"){Warn "This URL uses unencrypted HTTP. The file may be modified in transit."}
 if($Sha256 -and $Sha256 -notmatch '^[a-fA-F0-9]{64}$'){throw "SHA-256 must contain exactly 64 hexadecimal characters."}
 $destination=[IO.Path]::GetFullPath($OutputPath)
 $parent=[IO.Path]::GetDirectoryName($destination)
 if(-not (Test-Path -LiteralPath $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
 if((Test-Path -LiteralPath $destination) -and -not $Force){throw "The destination already exists. Use -Force to replace it."}
 $temp=$destination+".overgit-"+[guid]::NewGuid().ToString("N")+".part"
 try{
  Info "Downloading from $($parsed.Host)..."
  Invoke-WebRequest -Uri $Url -OutFile $temp -UseBasicParsing -Headers @{"User-Agent"="OverGit/$OverGitVersion"} -MaximumRedirection 10
  if(-not (Test-Path -LiteralPath $temp) -or (Get-Item -LiteralPath $temp).Length -eq 0){throw "The download returned an empty file."}
  $actual=Get-Sha256 $temp
  if($Sha256){
   if($actual -ne $Sha256.ToLowerInvariant()){throw "SHA-256 verification failed. The downloaded file was rejected."}
   Good "SHA-256 checksum verified."
  }else{Warn "No checksum supplied. The file was downloaded but its publisher integrity was not independently verified."}
  if((Test-Path -LiteralPath $destination) -and $Force){Remove-Item -LiteralPath $destination -Force}
  Move-Item -LiteralPath $temp -Destination $destination
  Good "Saved to $destination"
  Info "SHA-256: $actual"
  Info "OverGit does not run downloaded files automatically."
 }finally{if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue}}
}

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
  if((Get-Sha256 $installer) -ne $expected){throw "Node.js checksum verification failed. Refusing to install."}
  Good "Node.js checksum verified."
  Assert-Administrator
  Info "Installing Node.js $version..."
  $proc=Start-Process -FilePath "msiexec.exe" -ArgumentList @("/i",('"' + $installer + '"'),"/qn","/norestart") -Wait -PassThru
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
   if((Get-Sha256 $installer) -ne $expected){throw "Git checksum verification failed. Refusing to install."}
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
 Write-Host "A standalone installer and file downloader.";Write-Host ""
 Write-Host "Usage:"
 Write-Host "  .\overgit.ps1 help"
 Write-Host "  .\overgit.ps1 list"
 Write-Host "  .\overgit.ps1 install <tool>"
 Write-Host "  .\overgit.ps1 download -Url <url> -OutputPath <file> [-Sha256 <hash>] [-Force]"
 Write-Host "  .\overgit.ps1 version";Write-Host ""
 Write-Host "Tools: node, npm, git";Write-Host "Downloads: HTTP/HTTPS files; optional SHA-256 verification";Write-Host ""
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
  "download"{Download-File}
  default{throw "Unknown command '$Command'. Run '.\overgit.ps1 help'."}
 }
}catch{Fail $_.Exception.Message;exit 1}
