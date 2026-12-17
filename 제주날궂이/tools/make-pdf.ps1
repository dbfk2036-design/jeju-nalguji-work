# report.html 을 A4 PDF 파일(report.pdf)로 만든다. (Edge 또는 Chrome 이 있어야 해요)
param([string]$Html = "report.html", [string]$Out = "report.pdf")
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$browser = @("C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe","C:\Program Files\Microsoft\Edge\Application\msedge.exe","C:\Program Files\Google\Chrome\Application\chrome.exe","C:\Program Files (x86)\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $browser) { throw "Edge 또는 Chrome 을 찾지 못했어요." }
$src = (New-Object System.Uri((Resolve-Path $Html).Path)).AbsoluteUri
$dst = Join-Path $root $Out
$prof = Join-Path $env:TEMP "jeju-pdf-profile"
& $browser --headless=new --disable-gpu --no-first-run --user-data-dir="$prof" --no-pdf-header-footer --virtual-time-budget=8000 "--print-to-pdf=$dst" $src | Out-Null
$t = 0; while (-not (Test-Path $dst) -and $t -lt 30) { Start-Sleep -Seconds 1; $t++ }
if (-not (Test-Path $dst)) { throw "PDF 를 만들지 못했어요." }
"created: $Out ($([math]::Round((Get-Item $dst).Length/1KB)) KB)"
