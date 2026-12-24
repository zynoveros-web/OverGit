# Compatibility launcher for the OverGit 0.1/0.2 script.
$target=Join-Path $env:LOCALAPPDATA "OverGit\og.ps1"
if(Test-Path $target){& $target @args;exit $LASTEXITCODE}
Write-Host "Install the OverGit command first:" -ForegroundColor Yellow
Write-Host 'irm https://raw.githubusercontent.com/zynoveros-web/OverGit/main/setup.ps1 | iex'
exit 1
