# One-time OverGit setup. Run:
# irm https://raw.githubusercontent.com/zynoveros-web/OverGit/main/setup.ps1 | iex
$ErrorActionPreference="Stop"
$base="https://raw.githubusercontent.com/zynoveros-web/OverGit/main"
try{[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}catch{}
$ogRoot=Join-Path $env:LOCALAPPDATA "OverGit"
$bin=Join-Path $ogRoot "bin"
New-Item -ItemType Directory -Path $bin -Force|Out-Null
Write-Host "[OverGit] Installing the command..." -ForegroundColor Cyan
Invoke-WebRequest -Uri "$base/og.ps1" -OutFile (Join-Path $ogRoot "og.ps1") -UseBasicParsing
$cmd='@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%LOCALAPPDATA%\OverGit\og.ps1" %*
exit /b %ERRORLEVEL%'
Set-Content -LiteralPath (Join-Path $bin "og.cmd") -Value $cmd -Encoding ASCII
$userPath=[Environment]::GetEnvironmentVariable("Path","User");$entries=@()
if($userPath){$entries=@($userPath -split ";" | Where-Object {$_})}
if(-not ($entries | Where-Object {$_.TrimEnd("\") -ieq $bin.TrimEnd("\")})){
 $entries+=$bin;[Environment]::SetEnvironmentVariable("Path",($entries -join ";"),"User")
}
if(-not (($env:Path -split ";") | Where-Object {$_.TrimEnd("\") -ieq $bin.TrimEnd("\")})){$env:Path="$bin;$env:Path"}
Write-Host "[  OK  ] OverGit installed at $ogRoot" -ForegroundColor Green
Write-Host "[  OK  ] 'og' is ready in this PowerShell session. Open a new terminal for future sessions." -ForegroundColor Green
Write-Host "Try: og help"
