# OverGit 0.7.0 - Windows PowerShell 5.1+
[CmdletBinding()]
param(
 [Parameter(Position=0)][string]$Command="help",
 [Parameter(Position=1)][string]$Package,
 [string]$Url, [string]$Output, [string]$Sha256, [string]$Source, [switch]$Force
)
$ErrorActionPreference="Stop"
$script:OGVersion="0.6.0"
$script:OGRoot=Join-Path $env:LOCALAPPDATA "OverGit"
$script:OGTools=Join-Path $script:OGRoot "tools"
$script:OGLog=Join-Path $script:OGRoot "logs"
New-Item -ItemType Directory -Path $script:OGLog -Force | Out-Null
$discovery=Join-Path $PSScriptRoot "src\OverGit.Discovery.ps1"
if(Test-Path -LiteralPath $discovery){. $discovery}else{Write-Warning "Discovery module missing. Re-run setup.ps1 to repair OverGit."}
function Log([string]$Message){$line="[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"),$Message;Add-Content -LiteralPath (Join-Path $script:OGLog "overgit.log") -Value $line}
function Say([string]$Message){Write-Host "[OverGit] $Message" -ForegroundColor Cyan;Log $Message}
function Good([string]$Message){Write-Host "[  OK  ] $Message" -ForegroundColor Green;Log $Message}
function Warn([string]$Message){Write-Host "[ WARN ] $Message" -ForegroundColor Yellow;Log ("WARN: "+$Message)}
function Fail([string]$Message){Log ("ERROR: "+$Message);throw $Message}
function SetTls{try{[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}catch{}}
function RefreshPath{$m=[Environment]::GetEnvironmentVariable("Path","Machine");$u=[Environment]::GetEnvironmentVariable("Path","User");$env:Path=(@($m,$u)|Where-Object{$_}) -join ";"}
function AddUserPath([string]$Folder){$old=[Environment]::GetEnvironmentVariable("Path","User");$items=@();if($old){$items=@($old -split ";"|Where-Object{$_})};$found=$false;foreach($i in $items){if($i.TrimEnd("\") -ieq $Folder.TrimEnd("\")){$found=$true}};if(-not $found){$items+=$Folder;[Environment]::SetEnvironmentVariable("Path",($items -join ";"),"User")};RefreshPath}
function GetWinget{$c=Get-Command winget.exe -ErrorAction SilentlyContinue;if($c){return $c.Source};$p=Join-Path $env:LOCALAPPDATA "Microsoft\WindowsApps\winget.exe";if(Test-Path -LiteralPath $p){return $p};return $null}
function InstallWinget([string]$Id,[string]$Label){
 $w=GetWinget
 if(-not $w){Fail "winget is missing. Install Microsoft App Installer, or use an installed Chocolatey/Scoop source with -Source choco or -Source scoop."}
 Say ("Installing "+$Label+" from winget ID "+$Id)
 & $w install --id $Id --exact --silent --accept-package-agreements --accept-source-agreements
 $code=$LASTEXITCODE
 if($code -ne 0){Fail ("winget failed with exit code "+$code+". Try: og search "+$Label)}
 RefreshPath
 Good ($Label+" installation command completed.")
}
function InstallDotNet{$dir=Join-Path $script:OGTools "dotnet";New-Item -ItemType Directory -Path $dir -Force|Out-Null;$file=Join-Path $env:TEMP ("og-dotnet-"+[guid]::NewGuid().ToString("N")+".ps1");try{Say "Downloading Microsoft official .NET installer";Invoke-WebRequest -Uri "https://dot.net/v1/dotnet-install.ps1" -OutFile $file -UseBasicParsing;$global:LASTEXITCODE=0;& $file -Channel LTS -InstallDir $dir;if($LASTEXITCODE -ne 0){Fail ("Microsoft .NET installer exited with code "+$LASTEXITCODE)};$exe=Join-Path $dir "dotnet.exe";if(-not(Test-Path -LiteralPath $exe)){Fail "The Microsoft installer did not create dotnet.exe. Check the log and network connection."};[Environment]::SetEnvironmentVariable("DOTNET_ROOT",$dir,"User");$env:DOTNET_ROOT=$dir;AddUserPath $dir;Good ".NET SDK installed";& $exe --version}finally{if(Test-Path $file){Remove-Item $file -Force -ErrorAction SilentlyContinue}}}
function InstallGit{$w=GetWinget;if($w){InstallWinget "Git.Git" "Git for Windows";return};Say "winget unavailable; fetching Git for Windows from its official GitHub releases";$headers=@{"User-Agent"="OverGit/$script:OGVersion";"Accept"="application/vnd.github+json"};$release=Invoke-RestMethod -Uri "https://api.github.com/repos/git-for-windows/git/releases/latest" -Headers $headers;$asset=$release.assets|Where-Object{$_.name -match "^Git-.*-64-bit\.exe$"}|Select-Object -First 1;if(-not $asset){Fail "No 64-bit Git installer found in the official release."};$tmp=Join-Path $env:TEMP ("og-git-"+[guid]::NewGuid().ToString("N")+".exe");try{Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $tmp -UseBasicParsing -Headers @{"User-Agent"="OverGit/$script:OGVersion"};$sig=Get-AuthenticodeSignature -FilePath $tmp;if($sig.Status -ne "Valid"){Fail ("Git installer signature is not valid: "+$sig.Status+". Refusing to execute.")};Say "Verified signed Git installer; starting silent setup";$p=Start-Process -FilePath $tmp -ArgumentList @("/VERYSILENT","/NORESTART","/NOCANCEL","/SP-") -Wait -PassThru;if($p.ExitCode -ne 0){Fail ("Git setup exited with code "+$p.ExitCode)};$git=Join-Path $env:ProgramFiles "Git\cmd";if(Test-Path $git){AddUserPath $git};RefreshPath;$g=Get-Command git -ErrorAction SilentlyContinue;if($g){& git --version;Good "Git installed"}else{Warn "Git setup completed; open a new terminal so PATH refreshes"}}finally{if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue}}}
function GetPackageManagers{
 $found=@()
 if(GetWinget){$found+="winget"}
 if(Get-Command choco.exe -ErrorAction SilentlyContinue){$found+="choco"}
 if((Get-Command scoop.ps1 -ErrorAction SilentlyContinue) -or (Get-Command scoop -ErrorAction SilentlyContinue)){$found+="scoop"}
 return ,$found
}
function InstallAnyPackage([string]$Name,[string]$PreferredSource){
 $sources=GetPackageManagers
 if($PreferredSource){if($PreferredSource -notin @("winget","choco","scoop")){Fail "Source must be winget, choco, or scoop"};$sources=@($PreferredSource);if($PreferredSource -notin (GetPackageManagers)){Fail ($PreferredSource+" is not installed or available on this PC.")}}
 if($sources.Count -eq 0){Fail "No supported package manager found. Install Microsoft App Installer (winget), Chocolatey, or Scoop, then retry."}
 foreach($source in $sources){
  Say ("Trying "+$source+" for package: "+$Name)
  if($source -eq "winget"){
   $w=GetWinget
   if($Name -match "^[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)+$"){& $w install --id $Name --exact --silent --accept-package-agreements --accept-source-agreements}
   else{& $w install --name $Name --exact --silent --accept-package-agreements --accept-source-agreements}
   $code=$LASTEXITCODE
  }elseif($source -eq "choco"){
   & choco.exe install $Name --yes --no-progress
   $code=$LASTEXITCODE
  }else{
   & scoop install $Name
   $code=$LASTEXITCODE
  }
  if($code -eq 0){RefreshPath;Good ("Package manager "+$source+" completed installation of "+$Name);return}
  Warn ($source+" could not install "+$Name+" (exit code "+$code+"); checking next available source.")
 }
 Fail ("No configured package manager could install "+$Name+". Run og search "+$Name+" and check the package ID/source.")
}
function InstallPackage([string]$Name,[string]$PreferredSource){
 switch($Name.ToLowerInvariant()){
  "dotnet"{InstallDotNet;break}
  "dotnet-sdk"{InstallDotNet;break}
  "net"{InstallDotNet;break}
  "git"{InstallGit;break}
  "node"{InstallWinget "OpenJS.NodeJS.LTS" "Node.js LTS";break}
  "nodejs"{InstallWinget "OpenJS.NodeJS.LTS" "Node.js LTS";break}
  "python"{InstallWinget "Python.Python.3.14" "Python";break}
  "python3"{InstallWinget "Python.Python.3.14" "Python";break}
  "vscode"{InstallWinget "Microsoft.VisualStudioCode" "Visual Studio Code";break}
  "code"{InstallWinget "Microsoft.VisualStudioCode" "Visual Studio Code";break}
  "7zip"{InstallWinget "7zip.7zip" "7-Zip";break}
  "powershell"{InstallWinget "Microsoft.PowerShell" "PowerShell 7";break}
  default{if($PreferredSource){InstallAnyPackage $Name $PreferredSource}else{InstallOGDiscovered $Name}}
 }
}
function DownloadFile{if(-not $Url){Fail "Usage: og download -Url URL -Output FILE"};if(-not $Output){Fail "Supply -Output FILE"};$uri=$null;if(-not [Uri]::TryCreate($Url,[UriKind]::Absolute,[ref]$uri)){Fail "Invalid URL"};if($uri.Scheme -notin @("https","http")){Fail "Only HTTP and HTTPS are supported"};if($Sha256 -and $Sha256 -notmatch "^[a-fA-F0-9]{64}$"){Fail "SHA-256 must contain 64 hexadecimal characters"};$dest=[IO.Path]::GetFullPath($Output);if ((Test-Path $dest) -and (-not $Force)){Fail "Destination exists. Add -Force to replace it"};$parent=[IO.Path]::GetDirectoryName($dest);if(-not(Test-Path $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null};$tmp=$dest+"."+[guid]::NewGuid().ToString("N")+".part";try{Say ("Downloading "+$uri.Host);Invoke-WebRequest -Uri $Url -OutFile $tmp -UseBasicParsing;if((Get-Item $tmp).Length -eq 0){Fail "Downloaded file is empty"};$hash=(Get-FileHash $tmp -Algorithm SHA256).Hash.ToLowerInvariant();if($Sha256){if($hash -ne $Sha256.ToLowerInvariant()){Fail "SHA-256 mismatch; file rejected"};Good "SHA-256 verified"}else{Warn "No checksum provided; publisher integrity is not verified"};if(Test-Path $dest){Remove-Item $dest -Force};Move-Item $tmp $dest;Good ("Saved "+$dest)}finally{if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue}}}
function SearchPackage([string]$Name){
 if(-not $Name){Fail "Usage: og search PACKAGE"}
 $w=GetWinget
 if(-not $w){Fail "winget is required for search. Install Microsoft App Installer."}
 Say ("Searching winget catalog for "+$Name)
 & $w search $Name
 if($LASTEXITCODE -ne 0){Fail ("winget search failed with exit code "+$LASTEXITCODE)}
}
function HelpText{
 Write-Host ""
 Write-Host ("OVERGIT "+$script:OGVersion) -ForegroundColor White
 Write-Host "og install PACKAGE|GITHUB-URL|INSTALLER-URL [-Source winget|choco|scoop]"
 Write-Host "og upgrade PACKAGE"
 Write-Host "og upgrade --all"
 Write-Host "og search PACKAGE"
 Write-Host "og list"
 Write-Host "og download -Url URL -Output FILE [-Sha256 HASH] [-Force]"
 Write-Host "og doctor"
 Write-Host "og version"
 Write-Host ""
}
function ListPackages{
 Write-Host "Built-in shortcuts:"
 $rows=@([pscustomobject]@{Name="dotnet";Info=".NET SDK LTS"},[pscustomobject]@{Name="git";Info="Git for Windows"},[pscustomobject]@{Name="node";Info="Node.js LTS"},[pscustomobject]@{Name="python";Info="Python"},[pscustomobject]@{Name="vscode";Info="Visual Studio Code"},[pscustomobject]@{Name="7zip";Info="7-Zip"},[pscustomobject]@{Name="powershell";Info="PowerShell 7"})
 $rows|Format-Table -AutoSize
 Write-Host "For the full available catalog, use: og search PACKAGE"
 Write-Host "Any package ID or exact name can be passed to: og install PACKAGE"
}
function Doctor{
 Write-Host ("OverGit "+$script:OGVersion)
 Write-Host ("PowerShell "+$PSVersionTable.PSVersion)
 Write-Host ("Log: "+(Join-Path $script:OGLog "overgit.log"))
 $managers=GetPackageManagers
 if($managers.Count){Good ("Package managers available: "+($managers -join ", "))}else{Warn "No package managers found (winget/choco/scoop)"}
 foreach($n in @("og","dotnet","git","node","npm","python","code","winget","choco","scoop")){$c=Get-Command $n -ErrorAction SilentlyContinue;if($c){Good ($n+" -> "+$c.Source)}else{Warn ($n+" not found on PATH")}}
}
SetTls
try{switch($Command.ToLowerInvariant()){"help"{HelpText;break}"-h"{HelpText;break}"--help"{HelpText;break}"version"{Write-Host ("OverGit "+$script:OGVersion);break}"list"{ListPackages;break}"search"{SearchPackage $Package;break}"install"{if(-not $Package){Fail "Usage: og install PACKAGE"};InstallPackage $Package $Source;break}"upgrade"{if(-not $Package){$Package="--all"};$w=GetWinget;if(-not $w){Fail "winget is required for upgrade commands"};if($Package -eq "--all"){& $w upgrade --all --silent --accept-package-agreements --accept-source-agreements}else{& $w upgrade --id $Package --exact --silent --accept-package-agreements --accept-source-agreements};if($LASTEXITCODE -ne 0){Fail ("Upgrade failed with exit code "+$LASTEXITCODE)};RefreshPath;Good "Upgrade command completed";break}"download"{DownloadFile;break}"doctor"{Doctor;break}default{Fail ("Unknown command "+$Command+". Run og help")}}}catch{Write-Host ("[ERROR] "+$_.Exception.Message) -ForegroundColor Red;Write-Host ("Log file: "+(Join-Path $script:OGLog "overgit.log")) -ForegroundColor DarkGray;exit 1}

