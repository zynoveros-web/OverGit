# OverGit bootstrapper 0.6.0
$ErrorActionPreference="Stop"
try{[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12}catch{}
$base="https://raw.githubusercontent.com/zynoveros-web/OverGit/main"
$root=Join-Path $env:LOCALAPPDATA "OverGit"
$bin=Join-Path $root "bin"
New-Item -ItemType Directory -Path $bin -Force|Out-Null
$moduleDir=Join-Path $root "src"
New-Item -ItemType Directory -Path $moduleDir -Force|Out-Null
$tmp=Join-Path $env:TEMP ("og-bootstrap-"+[guid]::NewGuid().ToString("N")+".ps1")
try{
 Write-Host "[OverGit] Downloading current installer..." -ForegroundColor Cyan
 Invoke-WebRequest -Uri ($base+"/og.ps1") -OutFile $tmp -UseBasicParsing
 if((Get-Item $tmp).Length -lt 1000){throw "Downloaded CLI file is unexpectedly small."}
 $target=Join-Path $root "og.ps1"
 Move-Item -LiteralPath $tmp -Destination $target -Force
 $module=Join-Path $moduleDir "OverGit.Discovery.ps1"
 Invoke-WebRequest -Uri ($base+"/src/OverGit.Discovery.ps1") -OutFile $module -UseBasicParsing
 if((Get-Item $module).Length -lt 1000){throw "Discovery module download failed or was incomplete."}
 $shim="@echo off`r`npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File `"%LOCALAPPDATA%\OverGit\og.ps1`" %*`r`nexit /b %ERRORLEVEL%`r`n"
 Set-Content -LiteralPath (Join-Path $bin "og.cmd") -Value $shim -Encoding ASCII
 $old=[Environment]::GetEnvironmentVariable("Path","User");$parts=@();if($old){$parts=@($old -split ";"|Where-Object{$_})};$has=$false;foreach($p in $parts){if($p.TrimEnd("\") -ieq $bin.TrimEnd("\")){$has=$true}};if(-not $has){$parts+=$bin;[Environment]::SetEnvironmentVariable("Path",($parts -join ";"),"User")}
 if(-not (($env:Path -split ";")|Where-Object{$_.TrimEnd("\") -ieq $bin.TrimEnd("\")})){$env:Path=$bin+";"+$env:Path}
 Write-Host "[  OK  ] OverGit CLI installed." -ForegroundColor Green
 Write-Host ("Location: "+$target)
 Write-Host "Run: og help"
 Write-Host "If og is not recognized, close and reopen PowerShell."
 & $target version
}finally{if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue}}
