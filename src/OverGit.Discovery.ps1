# OverGit 0.7.0 discovery and application installer - Windows PowerShell 5.1+
function GetOGJson([string]$Uri) {
  Invoke-RestMethod -Uri $Uri -Headers @{ "User-Agent"="OverGit"; "Accept"="application/vnd.github+json" } -UseBasicParsing
}
function GetOGKind([string]$Name) {
  if($Name -match '(?i)\.msi$'){return "msi"}
  if($Name -match '(?i)\.exe$'){return "exe"}
  if($Name -match '(?i)\.(zip|7z)$'){return "archive"}
  return "other"
}
function TestOGInstalled([string]$Name) {
  $roots=@("HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*","HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*","HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*")
  foreach($root in $roots) {
    $match=Get-ItemProperty $root -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -and $_.DisplayName -like ("*"+$Name+"*") } | Select-Object -First 1
    if($match){return $match.DisplayName}
  }
  return $null
}
function InstallOGInstallerAsset($Asset,[string]$AppName) {
  $kind=GetOGKind $Asset.name
  if($kind -notin @("msi","exe")){throw "The release asset '$($Asset.name)' is not a Windows installer. OverGit will not call an archive an installed app. Choose an MSI or EXE installer asset."}
  $tmp=Join-Path $env:TEMP ("og-install-"+[guid]::NewGuid().ToString("N")+"-"+$Asset.name)
  try {
    Write-Host "[OverGit] Downloading Windows installer: $($Asset.name)" -ForegroundColor Cyan
    Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $tmp -UseBasicParsing
    if((Get-Item $tmp).Length -le 0){throw "Downloaded installer is empty."}
    $sig=Get-AuthenticodeSignature -FilePath $tmp
    if($sig.Status -ne "Valid"){throw "Publisher signature is not valid ($($sig.Status)); refusing to execute this installer."}
    $before=TestOGInstalled $AppName
    if($kind -eq "msi") {
      Write-Host "[OverGit] Launching Windows Installer..." -ForegroundColor Cyan
      $p=Start-Process -FilePath "msiexec.exe" -ArgumentList @("/i",('"{0}"' -f $tmp),"/passive","/norestart") -Wait -PassThru
      if($p.ExitCode -notin @(0,3010)){throw "MSI installer failed with exit code $($p.ExitCode)."}
    } else {
      Write-Host "Verified publisher: $($sig.SignerCertificate.Subject)" -ForegroundColor Green
      Write-Host "The installer will open normally. Complete its setup wizard."
      $p=Start-Process -FilePath $tmp -Wait -PassThru
      if($p.ExitCode -notin @(0,3010)){throw "Application installer exited with code $($p.ExitCode)."}
    }
    Start-Sleep -Seconds 2
    $after=TestOGInstalled $AppName
    if($after) {
      Write-Host "[  OK  ] Installed and detected: $after" -ForegroundColor Green
    } elseif($before) {
      Write-Host "[  OK  ] Installer completed. Existing registration detected: $before" -ForegroundColor Green
    } else {
      Write-Warning "Installer exited successfully, but Windows uninstall registry did not expose a matching '$AppName' entry. Verify the app in Start menu."
    }
  } finally {
    if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue}
  }
}
function InstallOGGitHub([string]$InputText) {
  $owner=$null
  $repo=$null
  if($InputText -match '^https://github\.com/([^/]+)/([^/?#]+)') {
    $owner=$Matches[1]
    $repo=$Matches[2] -replace '\.git$',''
  } elseif($InputText -match '^([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)$') {
    $owner=$Matches[1]
    $repo=$Matches[2]
  } else {
    $q=[Uri]::EscapeDataString($InputText)
    $found=GetOGJson ("https://api.github.com/search/repositories?q="+$q+"+in:name&sort=stars&order=desc&per_page=5")
    if(-not $found.items -or $found.items.Count -eq 0){throw "No GitHub repositories found for '$InputText'."}
    Write-Host "GitHub repository matches:"
    for($i=0;$i -lt $found.items.Count;$i++) {
      $item=$found.items[$i]
      Write-Host (" [{0}] {1} | stars: {2} | {3}" -f ($i+1),$item.full_name,$item.stargazers_count,$item.description)
    }
    $choice=Read-Host "Choose exact repository number (0 cancels)"
    if($choice -notmatch '^[1-5]$' -or [int]$choice -gt $found.items.Count){throw "Repository selection cancelled."}
    $selected=$found.items[[int]$choice-1]
    $owner=$selected.owner.login
    $repo=$selected.name
  }
  Write-Host "[OverGit] Inspecting official GitHub releases for $owner/$repo..." -ForegroundColor Cyan
  $release=GetOGJson "https://api.github.com/repos/$owner/$repo/releases/latest"
  if(-not $release.assets -or $release.assets.Count -eq 0){throw "This project has no published release assets. A source-code archive is not an app installer. See https://github.com/$owner/$repo"}
  $assets=@($release.assets | Where-Object { (GetOGKind $_.name) -in @("msi","exe") -and $_.name -notmatch '(?i)(armv7|armhf|source|symbols|debug)' })
  if($assets.Count -eq 0){throw "The latest release has no Windows MSI or EXE installer. Available assets are not directly installable applications. See $($release.html_url)"}
  if($assets.Count -gt 1) {
    Write-Host "Windows installer choices:"
    for($i=0;$i -lt $assets.Count;$i++) {
      Write-Host (" [{0}] {1} ({2} MB)" -f ($i+1),$assets[$i].name,[math]::Round($assets[$i].size/1MB,1))
    }
    $choice=Read-Host "Choose installer number (0 cancels)"
    if($choice -notmatch '^[0-9]+$' -or [int]$choice -lt 1 -or [int]$choice -gt $assets.Count){throw "Installer selection cancelled."}
    $asset=$assets[[int]$choice-1]
  } else {$asset=$assets[0]}
  InstallOGInstallerAsset $asset $repo
}
function InstallOGDiscovered([string]$Target) {
  if($Target -match '^https://github\.com/'){InstallOGGitHub $Target;return}
  if($Target -match '^https?://') {
    $uri=[Uri]$Target
    $name=[IO.Path]::GetFileName($uri.AbsolutePath)
    if(-not $name){throw "URL must point directly to a Windows .msi or .exe installer."}
    $asset=[pscustomobject]@{name=$name;browser_download_url=$Target}
    InstallOGInstallerAsset $asset ([IO.Path]::GetFileNameWithoutExtension($name))
    return
  }
  $winget=Get-Command winget.exe -ErrorAction SilentlyContinue
  if($winget) {
    Write-Host "[OverGit] Searching and installing '$Target' from the Windows app catalog..." -ForegroundColor Cyan
    & $winget.Source install --name $Target --exact --interactive --accept-package-agreements --accept-source-agreements
    $code=$LASTEXITCODE
    if($code -eq 0) {
      Start-Sleep -Seconds 2
      $installed=TestOGInstalled $Target
      if($installed){Write-Host "[  OK  ] Installed and detected: $installed" -ForegroundColor Green}
      else{Write-Warning "winget reported success, but no matching uninstall entry was detected. Check Start menu and run og doctor."}
      return
    }
    Write-Host "[OverGit] No exact catalog install succeeded (exit $code). Searching GitHub..." -ForegroundColor Yellow
  }
  InstallOGGitHub $Target
}
