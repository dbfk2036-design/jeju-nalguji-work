# 배포용 zip 만들기 + 버전 올리기
#   사용 예
#     .\tools\release.ps1                      → 현재 버전으로 zip 만들기
#     .\tools\release.ps1 -Bump patch          → 1.2.0 → 1.2.1 올린 뒤 zip
#     .\tools\release.ps1 -Bump minor          → 1.2.0 → 1.3.0
#     .\tools\release.ps1 -Bump major          → 1.2.0 → 2.0.0
# manifest.json 의 version / version_name 을 함께 고치고, releases\survey-form-filler-v<버전>.zip 을 만듭니다.
# CHANGELOG.md 는 직접 적어 주세요. (이 스크립트는 버전이 CHANGELOG 에 있는지만 확인해서 알려 줍니다)
param([ValidateSet('none','patch','minor','major')][string]$Bump = 'none')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$root = Split-Path $PSScriptRoot -Parent
$mfPath = Join-Path $root 'manifest.json'
$raw = [IO.File]::ReadAllText($mfPath, [Text.Encoding]::UTF8)
$m = [regex]::Match($raw, '"version"\s*:\s*"(\d+)\.(\d+)\.(\d+)"')
if (-not $m.Success) { throw 'manifest.json 에서 version 을 찾지 못했습니다.' }
$maj=[int]$m.Groups[1].Value; $min=[int]$m.Groups[2].Value; $pat=[int]$m.Groups[3].Value
switch ($Bump) { 'major' {$maj++;$min=0;$pat=0} 'minor' {$min++;$pat=0} 'patch' {$pat++} }
$ver = "$maj.$min.$pat"
if ($Bump -ne 'none') {
  $raw = [regex]::Replace($raw, '"version"\s*:\s*"[\d.]+"', "`"version`": `"$ver`"", 1)
  $raw = [regex]::Replace($raw, '"version_name"\s*:\s*"[^"]*"', "`"version_name`": `"$ver`"", 1)
  [IO.File]::WriteAllText($mfPath, $raw, (New-Object Text.UTF8Encoding($false)))
  Write-Host "버전을 $ver 로 올렸어요. CHANGELOG.md 에 변경 내용을 적어 주세요."
}
$cl = Get-Content (Join-Path $root 'CHANGELOG.md') -Raw -Encoding UTF8
if ($cl -notmatch [regex]::Escape("[$ver]")) { Write-Warning "CHANGELOG.md 에 [$ver] 항목이 없습니다." }

$files = 'manifest.json','background.js','content.js','parser.js','xlsx.js','README.md','CHANGELOG.md','template\survey-template.xlsx'
$outDir = Join-Path $root 'releases'
New-Item -ItemType Directory -Force $outDir | Out-Null
$zipPath = Join-Path $outDir "survey-form-filler-v$ver.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
$zip = [IO.Compression.ZipFile]::Open($zipPath, 'Create')
foreach ($f in $files) {
  $src = Join-Path $root $f
  if (-not (Test-Path $src)) { throw "파일이 없습니다: $f" }
  [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $src, ($f -replace '\\','/'), [IO.Compression.CompressionLevel]::Optimal)
}
$zip.Dispose()
"만들었어요: $zipPath  (v$ver, $((Get-Item $zipPath).Length) bytes)"
