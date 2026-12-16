# docs/응답데이터.json → 설문결과.xlsx(응답 원본 + 문항별 집계 시트) 만들기
# 사용 (제주날궃이 폴더에서): powershell -ExecutionPolicy Bypass -File tools\make-results.ps1
param([string]$Data = "docs\응답데이터.json", [string]$Out = "docs\설문결과.xlsx")
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$d = Get-Content -Raw -Encoding UTF8 $Data | ConvertFrom-Json

function X([string]$s){ if($null -eq $s){return ''}; return [Security.SecurityElement]::Escape($s) }
function ColName([int]$i){ $n=''; $i++; while($i -gt 0){ $m=($i-1)%26; $n=[char](65+$m)+$n; $i=[math]::Floor(($i-1)/26) }; return $n }
function CellXml($r,$c,$v,$style){
  $ref = (ColName $c) + $r; $sAttr = if($style){ " s=`"$style`"" } else { '' }
  if($v -is [int] -or $v -is [double]){ return "<c r=`"$ref`"$sAttr><v>$v</v></c>" }
  if([string]::IsNullOrEmpty([string]$v)){ return '' }
  return "<c r=`"$ref`" t=`"inlineStr`"$sAttr><is><t xml:space=`"preserve`">$(X ([string]$v))</t></is></c>"
}
function RowXml($r,$vals,$style){ $cs = for($c=0;$c -lt $vals.Count;$c++){ CellXml $r $c $vals[$c] $style }; return "<row r=`"$r`">$($cs -join '')</row>" }

# 응답 풀기
$qs = @($d.questions); $resp = @()
foreach($line in $d.rows){
  $p = $line -split '\|'
  $row = [ordered]@{ time = $p[0]; ans = @() }
  for($q=0;$q -lt 9;$q++){
    $opts = @($qs[$q].options); $idx = @($p[$q+1].ToCharArray() | ForEach-Object { [int][string]$_ })
    $row.ans += ,@($idx | ForEach-Object { $opts[$_] })
  }
  $row.comment = if($p[10] -eq '-'){ '' } else { $d.comments[[int]$p[10]] }
  $resp += [pscustomobject]$row
}

# sheet1: 응답 (원본)
$h = @('번호','제출시각') + ($qs | ForEach-Object { "Q$($_.no). $($_.title)" })
$s1 = New-Object Text.StringBuilder
[void]$s1.Append((RowXml 1 $h 1))
for($i=0;$i -lt $resp.Count;$i++){
  $r = $resp[$i]; $v = @(($i+1), "2026-12-16 $($r.time)")
  foreach($a in $r.ans){ $v += ($a -join ', ') }
  $v += $r.comment
  [void]$s1.Append((RowXml ($i+2) $v 2))
}
$w1 = @(6,20,16,16,26,34,36,26,40,34,26,50) | Select-Object -First $h.Count
# sheet2: 문항별 집계
$s2 = New-Object Text.StringBuilder; $ri = 1
[void]$s2.Append((RowXml $ri @('문항','보기','응답 수','비율(%)') 1)); $ri++
$n = $resp.Count
for($q=0;$q -lt 9;$q++){
  foreach($o in $qs[$q].options){
    $cnt = @($resp | Where-Object { $_.ans[$q] -contains $o }).Count
    [void]$s2.Append((RowXml $ri @("Q$($qs[$q].no). $($qs[$q].title)", $o, [int]$cnt, [math]::Round(100*$cnt/$n,1)) 2)); $ri++
  }
}
$cc = @($resp | Where-Object { $_.comment }).Count
[void]$s2.Append((RowXml $ri @("Q10. 자유 의견", '응답한 사람', [int]$cc, [math]::Round(100*$cc/$n,1)) 2)); $ri++
[void]$s2.Append((RowXml ($ri+1) @("※ 체크박스 문항은 복수 응답이라 비율 합이 100%를 넘을 수 있습니다. 응답 $n 개는 테스트용 가상 데이터입니다.") 0))

function Cols($w){ -join (0..($w.Count-1) | ForEach-Object { "<col min=`"$($_+1)`" max=`"$($_+1)`" width=`"$($w[$_])`" customWidth=`"1`"/>" }) }
$ns = 'xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
$freeze = '<sheetViews><sheetView workbookViewId="0" tabSelected="1"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>'
$sheet1 = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><worksheet $ns>$freeze<cols>$(Cols $w1)</cols><sheetData>$($s1.ToString())</sheetData></worksheet>"
$sheet2 = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><worksheet $ns><sheetViews><sheetView workbookViewId=`"0`"><pane ySplit=`"1`" topLeftCell=`"A2`" activePane=`"bottomLeft`" state=`"frozen`"/></sheetView></sheetViews><cols>$(Cols @(60,44,10,10))</cols><sheetData>$($s2.ToString())</sheetData></worksheet>"

$ct = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>'
$rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>'
$wb = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="응답" sheetId="1" r:id="rId1"/><sheet name="문항별 집계" sheetId="2" r:id="rId2"/></sheets></workbook>'
$wbr = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>'
$st = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="맑은 고딕"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="맑은 고딕"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF0E7C86"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf></cellXfs></styleSheet>'

$outPath = [IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
if(Test-Path $outPath){ Remove-Item $outPath -Force }
$zip = [IO.Compression.ZipFile]::Open($outPath,'Create'); $enc = New-Object Text.UTF8Encoding($false)
function AddEntry($name,$text){ $e=$zip.CreateEntry($name,[IO.Compression.CompressionLevel]::Optimal); $s=$e.Open(); $b=$enc.GetBytes($text); $s.Write($b,0,$b.Length); $s.Close() }
AddEntry '[Content_Types].xml' $ct; AddEntry '_rels/.rels' $rels; AddEntry 'xl/workbook.xml' $wb; AddEntry 'xl/_rels/workbook.xml.rels' $wbr; AddEntry 'xl/styles.xml' $st
AddEntry 'xl/worksheets/sheet1.xml' $sheet1; AddEntry 'xl/worksheets/sheet2.xml' $sheet2
$zip.Dispose()
"created: $outPath (응답 $n 개, 집계 행 $($ri-2))"
