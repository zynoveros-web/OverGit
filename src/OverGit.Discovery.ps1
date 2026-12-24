# OverGit discovery engine - Windows PowerShell 5.1+
function GetOGJson([string]$Uri) {
  Invoke-RestMethod -Uri $Uri -Headers @{ "User-Agent"="OverGit"; "Accept"="application/vnd.github+json" } -UseBasicParsing
}
function GetOGKind([string]$Name) {
  switch -Regex ($Name.ToLowerInvariant()) { '\.msi$' {return "msi"} '\.zip$' {return "zip"} '\.exe$' {return "exe"} default {return "other"} }
}
function InstallOGAsset($Asset,[string]$AppName) {
  $kind=GetOGKind $Asset.name
  if($kind -notin @("msi","zip","exe")){throw "Unsupported asset format: $($Asset.name). Supported: MSI, ZIP, signed EXE."}
  $root=Join-Path $env:LOCALAPPDATA "OverGit\apps"
  $safe=($AppName -replace '[^A-Za-z0-9._-]','-')
  $dest=Join-Path $root $safe
  New-Item -ItemType Directory -Path $dest -Force | Out-Null
  $tmp=Join-Path $env:TEMP ("og-"+[guid]::NewGuid().ToString("N")+"-"+$Asset.name)
  try {
    Write-Host "[OverGit] Downloading $($Asset.name)..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $tmp -UseBasicParsing
    if((Get-Item $tmp).Length -le 0){throw "Downloaded asset is empty."}
    if($kind -eq "zip") {
      $target=Join-Path $dest ([IO.Path]::GetFileNameWithoutExtension($Asset.name))
      Expand-Archive -LiteralPath $tmp -DestinationPath $target -Force
      Write-Host "[  OK  ] Extracted to $target" -ForegroundColor Green
      Write-Host "Portable archive extracted. OverGit did not execute its contents."
    } elseif($kind -eq "msi") {
      $sig=Get-AuthenticodeSignature -FilePath $tmp
      if($sig.Status -ne "Valid"){throw "MSI signature invalid ($($sig.Status)); refusing to execute."}
      $p=Start-Process msiexec.exe -ArgumentList @("/i",('"{0}"' -f $tmp),"/passive","/norestart") -Wait -PassThru
      if($p.ExitCode -notin @(0,3010)){throw "MSI failed with exit code $($p.ExitCode)."}
      Write-Host "[  OK  ] MSI installation completed." -ForegroundColor Green
    } else {
      $sig=Get-AuthenticodeSignature -FilePath $tmp
      if($sig.Status -ne "Valid"){throw "EXE signature invalid ($($sig.Status)); refusing automatic execution."}
      $answer=Read-Host "Verified publisher: $($sig.SignerCertificate.Subject). Run installer interactively? (y/N)"
      if($answer -notmatch '^(y|yes)$'){throw "Cancelled. Download retained at $tmp"}
      $p=Start-Process -FilePath $tmp -Wait -PassThru
      if($p.ExitCode -ne 0){throw "Installer exited with code $($p.ExitCode)."}
      Write-Host "[  OK  ] Installer completed." -ForegroundColor Green
    }
  } finally { if(Test-Path $tmp){Remove-Item $tmp -Force -ErrorAction SilentlyContinue} }
}
function InstallOGGitHub([string]$InputText) {
  $owner=$null; $repo=$null
  if($InputText -match '^https://github\.com/([^/]+)/([^/?#]+)' -or $InputText -match '^([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)
    $owner=$Matches[1]; $repo=$Matches[2] -replace '\.git$',''
  } else {
    $q=[Uri]::EscapeDataString($InputText)
    $found=GetOGJson "https://api.github.com/search/repositories?q=$q+in:name&sort=stars&order=desc&per_page=5"
    if(-not $found.items -or $found.items.Count -eq 0){throw "No GitHub repositories found for '$InputText'."}
    Write-Host "GitHub repository matches:"
    for($i=0;$i -lt $found.items.Count;$i++){ $r=$found.items[$i]; Write-Host (" [{0}] {1}  stars:{2}  {3}" -f ($i+1),$r.full_name,$r.stargazers_count,$r.description) }
    $choice=Read-Host "Choose exact repository number (0 cancels)"
    if($choice -notmatch '^[1-5]$' -or [int]$choice -gt $found.items.Count){throw "Selection cancelled."}
    $selected=$found.items[[int]$choice-1]; $owner=$selected.owner.login; $repo=$selected.name
  }
  Write-Host "[OverGit] Inspecting releases for $owner/$repo..." -ForegroundColor Cyan
  $release=GetOGJson "https://api.github.com/repos/$owner/$repo/releases/latest"
  if(-not $release.assets -or $release.assets.Count -eq 0){throw "No published release assets. Source code is not necessarily an installable app. See https://github.com/$owner/$repo/releases"}
  $assets=@($release.assets | Where-Object { (GetOGKind $_.name) -in @("msi","zip","exe") -and $_.name -notmatch '(?i)(armv7|armhf)' })
  if($assets.Count -eq 0){throw "No supported MSI, ZIP or EXE assets in latest release: $($release.html_url)"}
  if($assets.Count -gt 1){
    Write-Host "Release assets:"
    for($i=0;$i -lt $assets.Count;$i++){Write-Host (" [{0}] {1} ({2} MB)" -f ($i+1),$assets[$i].name,[math]::Round($assets[$i].size/1MB,1))}
    $choice=Read-Host "Choose asset number (0 cancels)"
    if($choice -notmatch '^[0-9]+$' -or [int]$choice -lt 1 -or [int]$choice -gt $assets.Count){throw "Asset selection cancelled."}
    $asset=$assets[[int]$choice-1]
  } else {$asset=$assets[0]}
  InstallOGAsset $asset $repo
}
function InstallOGDiscovered([string]$Target) {
  if($Target -match '^https://github\.com/'){InstallOGGitHub $Target;return}
  if($Target -match '^https?://'){
    $uri=[Uri]$Target; $name=[IO.Path]::GetFileName($uri.AbsolutePath)
    if(-not $name){throw "URL must point directly to a file. For GitHub use its repository URL."}
    InstallOGAsset ([pscustomobject]@{name=$name;browser_download_url=$Target}) $name
    return
  }
  $winget=Get-Command winget.exe -ErrorAction SilentlyContinue
  if($winget){
    Write-Host "[OverGit] Trying exact name in the Windows package catalog..." -ForegroundColor Cyan
    & $winget.Source install --name $Target --exact --silent --accept-package-agreements --accept-source-agreements
    if($LASTEXITCODE -eq 0){Write-Host "[  OK  ] Installed from winget." -ForegroundColor Green;return}
    Write-Host "[OverGit] No exact winget install succeeded; searching GitHub releases..." -ForegroundColor Yellow
  }
  InstallOGGitHub $Target
}
) {
    $owner=$Matches[1]; $repo=$Matches[2] -replace '\.git$',''
  } else {
    $q=[Uri]::EscapeDataString($InputText)
    $found=GetOGJson "https://api.github.com/search/repositories?q=$q+in:name&sort=stars&order=desc&per_page=5"
    if(-not $found.items -or $found.items.Count -eq 0){throw "No GitHub repositories found for '$InputText'."}
    Write-Host "GitHub repository matches:"
    for($i=0;$i -lt $found.items.Count;$i++){ $r=$found.items[$i]; Write-Host (" [{0}] {1}  stars:{2}  {3}" -f ($i+1),$r.full_name,$r.stargazers_count,$r.description) }
    $choice=Read-Host "Choose exact repository number (0 cancels)"
    if($choice -notmatch '^[1-5]$' -or [int]$choice -gt $found.items.Count){throw "Selection cancelled."}
    $selected=$found.items[[int]$choice-1]; $owner=$selected.owner.login; $repo=$selected.name
  }
  Write-Host "[OverGit] Inspecting releases for $owner/$repo..." -ForegroundColor Cyan
  $release=GetOGJson "https://api.github.com/repos/$owner/$repo/releases/latest"
  if(-not $release.assets -or $release.assets.Count -eq 0){throw "No published release assets. Source code is not necessarily an installable app. See https://github.com/$owner/$repo/releases"}
  $assets=@($release.assets | Where-Object { (GetOGKind $_.name) -in @("msi","zip","exe") -and $_.name -notmatch '(?i)(armv7|armhf)' })
  if($assets.Count -eq 0){throw "No supported MSI, ZIP or EXE assets in latest release: $($release.html_url)"}
  if($assets.Count -gt 1){
    Write-Host "Release assets:"
    for($i=0;$i -lt $assets.Count;$i++){Write-Host (" [{0}] {1} ({2} MB)" -f ($i+1),$assets[$i].name,[math]::Round($assets[$i].size/1MB,1))}
    $choice=Read-Host "Choose asset number (0 cancels)"
    if($choice -notmatch '^[0-9]+$' -or [int]$choice -lt 1 -or [int]$choice -gt $assets.Count){throw "Asset selection cancelled."}
    $asset=$assets[[int]$choice-1]
  } else {$asset=$assets[0]}
  InstallOGAsset $asset $repo
}
function InstallOGDiscovered([string]$Target) {
  if($Target -match '^https://github\.com/'){InstallOGGitHub $Target;return}
  if($Target -match '^https?://'){
    $uri=[Uri]$Target; $name=[IO.Path]::GetFileName($uri.AbsolutePath)
    if(-not $name){throw "URL must point directly to a file. For GitHub use its repository URL."}
    InstallOGAsset ([pscustomobject]@{name=$name;browser_download_url=$Target}) $name
    return
  }
  $winget=Get-Command winget.exe -ErrorAction SilentlyContinue
  if($winget){
    Write-Host "[OverGit] Trying exact name in the Windows package catalog..." -ForegroundColor Cyan
    & $winget.Source install --name $Target --exact --silent --accept-package-agreements --accept-source-agreements
    if($LASTEXITCODE -eq 0){Write-Host "[  OK  ] Installed from winget." -ForegroundColor Green;return}
    Write-Host "[OverGit] No exact winget install succeeded; searching GitHub releases..." -ForegroundColor Yellow
  }
  InstallOGGitHub $Target
}
