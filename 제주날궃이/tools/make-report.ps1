# tools/report.template.html + docs/응답데이터.json → report.html (데이터를 HTML 안에 끼워 넣음)
# 사용 (제주날궃이 폴더에서): powershell -ExecutionPolicy Bypass -File tools\make-report.ps1
param([string]$Data = "docs\응답데이터.json", [string]$Template = "tools\report.template.html", [string]$Out = "report.html")
$json = Get-Content -Raw -Encoding UTF8 $Data | ConvertFrom-Json | ConvertTo-Json -Depth 6 -Compress
$json = $json -replace '</', '<\/'
$html = [IO.File]::ReadAllText((Resolve-Path $Template).Path, [Text.Encoding]::UTF8).Replace('/*DATA*/null', $json)
[IO.File]::WriteAllText([IO.Path]::GetFullPath((Join-Path (Get-Location) $Out)), $html, (New-Object Text.UTF8Encoding($false)))
"created: $Out ($($html.Length) chars)"
