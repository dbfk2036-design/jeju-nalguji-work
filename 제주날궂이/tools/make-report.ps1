# docs/설문결과.xlsx 의 "응답" 시트 → report.html (데이터를 HTML 안에 끼워 넣음)
# 사용 (제주날궂이 폴더에서): powershell -ExecutionPolicy Bypass -File tools\make-report.ps1
# 보기(선택지) 목록은 docs\응답데이터.json 의 questions 에서 가져옵니다.
param([string]$Xlsx = "docs\설문결과.xlsx", [string]$Meta = "docs\응답데이터.json", [string]$Template = "tools\report.template.html", [string]$Out = "report.html")
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function ReadEntry($zip, $name) {
  $e = $zip.GetEntry($name); if (-not $e) { return $null }
  $sr = New-Object IO.StreamReader($e.Open(), [Text.Encoding]::UTF8); $t = $sr.ReadToEnd(); $sr.Close(); return $t
}
function ColIndex([string]$ref) { $n = 0; foreach ($ch in ($ref -replace '\d', '').ToCharArray()) { $n = $n * 26 + ([int][char]$ch - 64) }; return $n - 1 }

$zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path $Xlsx).Path)
try {
  # 공유 문자열(엑셀에서 다시 저장한 파일) 지원
  $shared = @()
  $ssx = ReadEntry $zip 'xl/sharedStrings.xml'
  if ($ssx) { ([xml]$ssx).sst.si | ForEach-Object { $shared += (($_.InnerText)) } }
  # "응답" 시트 찾기 (없으면 첫 시트)
  $wb = [xml](ReadEntry $zip 'xl/workbook.xml'); $rel = [xml](ReadEntry $zip 'xl/_rels/workbook.xml.rels')
  $sheet = @($wb.workbook.sheets.sheet | Where-Object { $_.name -eq '응답' })[0]; if (-not $sheet) { $sheet = @($wb.workbook.sheets.sheet)[0] }
  $rid = $sheet.GetAttribute('id', 'http://schemas.openxmlformats.org/officeDocument/2006/relationships')
  $target = (@($rel.Relationships.Relationship | Where-Object { $_.Id -eq $rid })[0]).Target -replace '^/?(xl/)?', ''
  $sx = [xml](ReadEntry $zip "xl/$target")
  $rows = @()
  foreach ($r in $sx.worksheet.sheetData.row) {
    $vals = @{}
    foreach ($c in $r.c) {
      $i = ColIndex $c.r
      if ($c.t -eq 'inlineStr') { $v = $c.is.InnerText } elseif ($c.t -eq 's') { $v = $shared[[int]$c.v] } else { $v = [string]$c.v }
      $vals[$i] = $v
    }
    $max = if ($vals.Count) { ($vals.Keys | Measure-Object -Maximum).Maximum } else { -1 }
    $arr = @(); for ($k = 0; $k -le $max; $k++) { $arr += [string]$vals[$k] }
    $rows += , $arr
  }
} finally { $zip.Dispose() }

$header = $rows[0]; $body = @($rows | Select-Object -Skip 1 | Where-Object { $_.Count -gt 2 })
$metaData = Get-Content -Raw -Encoding UTF8 $Meta | ConvertFrom-Json
$qs = @()
for ($i = 2; $i -lt $header.Count; $i++) {
  $m = $metaData.questions[$i - 2]
  $qs += [ordered]@{ no = $i - 1; title = ($header[$i] -replace '^Q\d+\.\s*', ''); type = $m.type; options = @($m.options) }
}
$data = [ordered]@{ source = ($Xlsx -replace '\\', '/'); questions = $qs; rows = @($body | ForEach-Object { , @($_ | Select-Object -Skip 1) }) }
$json = ($data | ConvertTo-Json -Depth 6 -Compress) -replace '</', '<\/'
$html = [IO.File]::ReadAllText((Resolve-Path $Template).Path, [Text.Encoding]::UTF8).Replace('/*DATA*/null', $json)
[IO.File]::WriteAllText([IO.Path]::GetFullPath((Join-Path (Get-Location) $Out)), $html, (New-Object Text.UTF8Encoding($false)))
"created: $Out (응답 $($body.Count)개, 문항 $($qs.Count)개)"
