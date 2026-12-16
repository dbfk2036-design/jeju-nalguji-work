param([string]$Json, [string]$Out)
# 엑셀 설치 없이 .xlsx(시트 + 연결된 차트)를 직접 만든다. (Excel 자동화는 라이선스 만료로 사용 불가)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression
$all = Get-Content $Json -Raw -Encoding UTF8 | ConvertFrom-Json
$hdr = $all[0]; $d = @($all | Select-Object -Skip 1); $N = $d.Count

function X($s) { [Security.SecurityElement]::Escape([string]$s) }
function ColL($i) { $s = ''; $i++; while ($i -gt 0) { $m = ($i - 1) % 26; $s = [char](65 + $m) + $s; $i = [math]::Floor(($i - 1) / 26) }; $s }

function Tally($col, $multi, $order) {
  $t = @{}
  foreach ($r in $d) {
    $vals = if ($multi) { [string]$r.$col -split ', ' } else { @([string]$r.$col) }
    foreach ($v in $vals) { $v = $v.Trim(); if ($v) { $t[$v] = 1 + [int]$t[$v] } }
  }
  if ($order) {
    $o2 = @(); foreach ($o in $order) { if ($t.ContainsKey($o)) { $o2 += ,@($o, $t[$o]) } }
    foreach ($k in $t.Keys) { if ($order -notcontains $k) { $o2 += ,@($k, $t[$k]) } }
    return $o2
  }
  return @($t.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { ,@($_.Key, $_.Value) })
}

# 주관식 주제 묶기 (report.html 과 같은 규칙)
$themeDefs = @(
  @('외국어·번역 정보 부족', 'English|영어|통역'),
  @('혼자 여행의 불편(1인 식사·안전)', '혼자 다니니|해가 지면'),
  @('식당 대기·예약', '웨이팅|식당|예약'),
  @('아이·부모님 동반(난이도·접근성)', '아이|부모님'),
  @('날씨에 따른 대안 일정', '날씨|비가 오면'),
  @('교통·이동 동선', '버스|택시|렌터카|Google Maps'),
  @('장소 추천·지도 통합', '지도|사진 찍기')
)
$themeItems = @{}; foreach ($t in $themeDefs) { $themeItems[$t[0]] = New-Object System.Collections.ArrayList }
$other = New-Object System.Collections.ArrayList; $answered = 0
foreach ($r in $d) {
  $txt = ([string]$r.K).Trim(); if (-not $txt) { continue }; $answered++
  $hit = $null; foreach ($t in $themeDefs) { if ($txt -match $t[1]) { $hit = $t[0]; break } }
  if ($hit) { [void]$themeItems[$hit].Add($txt) } else { [void]$other.Add($txt) }
}
$themeRows = @()
foreach ($t in $themeDefs) { if ($themeItems[$t[0]].Count) {
  $q = $themeItems[$t[0]] | Group-Object | Sort-Object Count -Descending | Select-Object -First 1
  $themeRows += ,@($t[0], $themeItems[$t[0]].Count, [string]$q.Name) } }
if ($other.Count) { $themeRows += ,@('기타', $other.Count, [string]$other[0]) }
$themeRows = @($themeRows | Sort-Object { -$_[1] })

$ageOrder = '10대 이하','20대','30대','40대','50대','60대 이상'
$weaOrder = '자주 있다 (비·바람·안개 등)','가끔 있다','거의 없다','전혀 없다'
$emgOrder = '있다 — 도움받을 곳을 몰라 당황했다','있다 — 해결은 했지만 오래 걸렸다','없지만 걱정된 적은 있다','없다'
$multiNote = '복수 선택(최대 2개) · 비율은 응답자 수 기준'
$defs = @(
  @{n='Q1 연령대';        t=$hdr.B; note='단일 선택'; rows=(Tally 'B' $false $ageOrder); type='pie'; base=$N},
  @{n='Q2 동행';          t=$hdr.C; note='단일 선택'; rows=(Tally 'C' $false $null);     type='pie'; base=$N},
  @{n='Q3 이동수단';      t=$hdr.D; note='단일 선택'; rows=(Tally 'D' $false $null);     type='bar'; base=$N},
  @{n='Q4 이동 불편';     t=$hdr.E; note=$multiNote; rows=(Tally 'E' $true $null);      type='bar'; base=$N; multi=$true},
  @{n='Q5 정보 불편';     t=$hdr.F; note=$multiNote; rows=(Tally 'F' $true $null);      type='bar'; base=$N; multi=$true},
  @{n='Q6 식당·카페 불편'; t=$hdr.G; note='단일 선택'; rows=(Tally 'G' $false $null);     type='bar'; base=$N},
  @{n='Q7 날씨 경험';     t=$hdr.H; note='단일 선택'; rows=(Tally 'H' $false $weaOrder); type='col'; base=$N},
  @{n='Q8 비상 상황';     t=$hdr.I; note='단일 선택'; rows=(Tally 'I' $false $emgOrder); type='pie'; base=$N},
  @{n='Q9 원하는 기능';   t=$hdr.J; note=$multiNote; rows=(Tally 'J' $true $null);      type='bar'; base=$N; multi=$true},
  @{n='Q10 주관식 주제';  t=$hdr.K; note="주관식 · $answered명 응답, $($N-$answered)명 미응답 · 비슷한 내용끼리 묶음 · 비율은 응답한 사람 수 기준"; rows=$themeRows; type='bar'; base=$answered; text=$true}
)

# ---- 스타일 번호 (styles.xml 의 cellXfs 순서) ----
$S = @{ title=1; note=2; head=3; text=4; num=5; pct=6; bold=7; boldnum=8; boldpct=9; base=10; dt=11; rawhead=12; plain=13 }

function CStr($ref, $text, $s) { "<c r=`"$ref`" s=`"$s`" t=`"inlineStr`"><is><t xml:space=`"preserve`">$(X $text)</t></is></c>" }
function CNum($ref, $v, $s) { "<c r=`"$ref`" s=`"$s`"><v>$v</v></c>" }
function CFml($ref, $f, $cached, $s) { "<c r=`"$ref`" s=`"$s`"><f>$(X $f)</f><v>$cached</v></c>" }
function Row($r, $cells, $ht) { $h = if ($ht) { " ht=`"$ht`" customHeight=`"1`"" } else { '' }; "<row r=`"$r`"$h>$($cells -join '')</row>" }
$inv = [Globalization.CultureInfo]::InvariantCulture

function ChartXml($def, $last, $sheetName) {
  $q = "'" + ($sheetName -replace "'", "''") + "'"
  $rows = @($def.rows)
  $cat = ($rows | ForEach-Object -Begin { $i = 0 } -Process { "<c:pt idx=`"$i`"><c:v>$(X $_[0])</c:v></c:pt>"; $i++ }) -join ''
  $val = ($rows | ForEach-Object -Begin { $i = 0 } -Process { "<c:pt idx=`"$i`"><c:v>$($_[1])</c:v></c:pt>"; $i++ }) -join ''
  $cnt = $rows.Count
  $title = ($def.n -replace '^Q\d+ ', '') + ' (명)'
  $ser = "<c:idx val=`"0`"/><c:order val=`"0`"/><c:tx><c:strRef><c:f>$q!`$B`$5</c:f><c:strCache><c:ptCount val=`"1`"/><c:pt idx=`"0`"><c:v>응답수</c:v></c:pt></c:strCache></c:strRef></c:tx>"
  $catRef = "<c:cat><c:strRef><c:f>$q!`$A`$6:`$A`$$last</c:f><c:strCache><c:ptCount val=`"$cnt`"/>$cat</c:strCache></c:strRef></c:cat>"
  $valRef = "<c:val><c:numRef><c:f>$q!`$B`$6:`$B`$$last</c:f><c:numCache><c:formatCode>General</c:formatCode><c:ptCount val=`"$cnt`"/>$val</c:numCache></c:numRef></c:val>"
  $lblFlags = '<c:showLegendKey val="0"/><c:showVal val="1"/><c:showCatName val="0"/><c:showSerName val="0"/><c:showPercent val="0"/><c:showBubbleSize val="0"/>'
  if ($def.type -eq 'pie') {
    $colors = '0E7C86','F58A1F','FFD84A','6BB6C4','5A9E6F','D9695F','8D7BB5','9AA5B1'
    $dpt = (0..($cnt - 1) | ForEach-Object { "<c:dPt><c:idx val=`"$_`"/><c:bubble3D val=`"0`"/><c:spPr><a:solidFill><a:srgbClr val=`"$($colors[$_ % 8])`"/></a:solidFill></c:spPr></c:dPt>" }) -join ''
    $dl = '<c:dLbls><c:spPr><a:noFill/></c:spPr><c:dLblPos val="bestFit"/><c:showLegendKey val="0"/><c:showVal val="1"/><c:showCatName val="0"/><c:showSerName val="0"/><c:showPercent val="1"/><c:showBubbleSize val="0"/><c:separator>' + "`n" + '</c:separator><c:showLeaderLines val="1"/></c:dLbls>'
    $plot = "<c:pieChart><c:varyColors val=`"1`"/><c:ser>$ser$dpt$dl$catRef$valRef</c:ser><c:firstSliceAng val=`"0`"/></c:pieChart>"
    $legend = '<c:legend><c:legendPos val="r"/><c:overlay val="0"/></c:legend>'
  } else {
    $bardir = if ($def.type -eq 'bar') { 'bar' } else { 'col' }
    $dl = "<c:dLbls><c:spPr><a:noFill/></c:spPr><c:dLblPos val=`"outEnd`"/>$lblFlags</c:dLbls>"
    $sp = '<c:spPr><a:solidFill><a:srgbClr val="0E7C86"/></a:solidFill></c:spPr><c:invertIfNegative val="0"/>'
    if ($bardir -eq 'bar') {
      $catAx = '<c:catAx><c:axId val="50010"/><c:scaling><c:orientation val="maxMin"/></c:scaling><c:delete val="0"/><c:axPos val="l"/><c:numFmt formatCode="General" sourceLinked="0"/><c:majorTickMark val="none"/><c:minorTickMark val="none"/><c:tickLblPos val="nextTo"/><c:crossAx val="50020"/><c:crosses val="autoZero"/><c:auto val="1"/><c:lblAlgn val="ctr"/><c:lblOffset val="100"/><c:noMultiLvlLbl val="0"/></c:catAx>'
      $valAx = '<c:valAx><c:axId val="50020"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="b"/><c:majorGridlines><c:spPr><a:ln w="6350"><a:solidFill><a:srgbClr val="E6DCC6"/></a:solidFill></a:ln></c:spPr></c:majorGridlines><c:numFmt formatCode="General" sourceLinked="0"/><c:majorTickMark val="none"/><c:minorTickMark val="none"/><c:tickLblPos val="nextTo"/><c:crossAx val="50010"/><c:crosses val="max"/><c:crossBetween val="between"/></c:valAx>'
    } else {
      $catAx = '<c:catAx><c:axId val="50010"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="b"/><c:numFmt formatCode="General" sourceLinked="0"/><c:majorTickMark val="none"/><c:minorTickMark val="none"/><c:tickLblPos val="nextTo"/><c:crossAx val="50020"/><c:crosses val="autoZero"/><c:auto val="1"/><c:lblAlgn val="ctr"/><c:lblOffset val="100"/><c:noMultiLvlLbl val="0"/></c:catAx>'
      $valAx = '<c:valAx><c:axId val="50020"/><c:scaling><c:orientation val="minMax"/></c:scaling><c:delete val="0"/><c:axPos val="l"/><c:majorGridlines><c:spPr><a:ln w="6350"><a:solidFill><a:srgbClr val="E6DCC6"/></a:solidFill></a:ln></c:spPr></c:majorGridlines><c:numFmt formatCode="General" sourceLinked="0"/><c:majorTickMark val="none"/><c:minorTickMark val="none"/><c:tickLblPos val="nextTo"/><c:crossAx val="50010"/><c:crosses val="autoZero"/><c:crossBetween val="between"/></c:valAx>'
    }
    $plot = "<c:barChart><c:barDir val=`"$bardir`"/><c:grouping val=`"clustered`"/><c:varyColors val=`"0`"/><c:ser>$ser$sp$dl$catRef$valRef</c:ser><c:gapWidth val=`"60`"/><c:axId val=`"50010`"/><c:axId val=`"50020`"/></c:barChart>$catAx$valAx"
    $legend = ''
  }
  '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>' +
  '<c:chartSpace xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">' +
  '<c:roundedCorners val="0"/><c:chart>' +
  "<c:title><c:tx><c:rich><a:bodyPr/><a:lstStyle/><a:p><a:pPr><a:defRPr sz=`"1200`" b=`"1`"/></a:pPr><a:r><a:rPr lang=`"ko-KR`" sz=`"1200`" b=`"1`"/><a:t>$(X $title)</a:t></a:r></a:p></c:rich></c:tx><c:overlay val=`"0`"/></c:title>" +
  "<c:autoTitleDeleted val=`"0`"/><c:plotArea><c:layout/>$plot</c:plotArea>$legend<c:plotVisOnly val=`"1`"/><c:dispBlanksAs val=`"gap`"/></c:chart>" +
  '<c:spPr><a:solidFill><a:srgbClr val="FFFFFF"/></a:solidFill><a:ln w="9525"><a:solidFill><a:srgbClr val="E6DCC6"/></a:solidFill></a:ln></c:spPr>' +
  '<c:txPr><a:bodyPr/><a:lstStyle/><a:p><a:pPr><a:defRPr sz="1000"><a:latin typeface="Malgun Gothic"/><a:ea typeface="Malgun Gothic"/></a:defRPr></a:pPr><a:endParaRPr lang="ko-KR"/></a:p></c:txPr>' +
  '</c:chartSpace>'
}

$parts = [ordered]@{}   # 경로 -> 내용
$sheetNames = @()

for ($k = 0; $k -lt $defs.Count; $k++) {
  $def = $defs[$k]; $sn = $k + 1; $sheetNames += $def.n
  $rows = @($def.rows); $first = 6; $last = $first + $rows.Count - 1
  $xml = New-Object System.Collections.ArrayList
  [void]$xml.Add((Row 1 @((CStr 'A1' $def.t $S.title)) 22))
  [void]$xml.Add((Row 2 @((CStr 'A2' $def.note $S.note))))
  $baseLabel = if ($def.text) { '주관식 응답자 수 (수정 가능)' } else { '응답자 수 (수정 가능)' }
  [void]$xml.Add((Row 3 @((CStr 'A3' $baseLabel $S.text), (CNum 'B3' $def.base $S.base))))
  $heads = if ($def.text) { @('주제', '응답수', '비율', '대표 답변') } else { @('보기', '응답수', '비율') }
  $hc = @(); for ($c = 0; $c -lt $heads.Count; $c++) { $hc += (CStr "$(ColL $c)5" $heads[$c] $S.head) }
  [void]$xml.Add((Row 5 $hc))
  $r = $first
  foreach ($it in $rows) {
    $cells = @((CStr "A$r" $it[0] $S.text), (CNum "B$r" $it[1] $S.num), (CFml "C$r" "B$r/`$B`$3" ([string]([double]$it[1] / $def.base).ToString('R', $inv)) $S.pct))
    if ($def.text) { $cells += (CStr "D$r" $it[2] $S.text) }
    [void]$xml.Add((Row $r $cells)); $r++
  }
  $sum = ($rows | ForEach-Object { [int]$_[1] } | Measure-Object -Sum).Sum
  if ($def.multi) {
    [void]$xml.Add((Row $r @((CStr "A$r" '선택 합계(중복 선택 포함)' $S.bold), (CFml "B$r" "SUM(B${first}:B$last)" $sum $S.boldnum))))
  } else {
    [void]$xml.Add((Row $r @((CStr "A$r" '합계' $S.bold), (CFml "B$r" "SUM(B${first}:B$last)" $sum $S.boldnum), (CFml "C$r" "B$r/`$B`$3" ([string]([double]$sum / $def.base).ToString('R', $inv)) $S.boldpct))))
  }
  $widthA = if ($def.text) { 34 } else { 46 }
  $cols = "<col min=`"1`" max=`"1`" width=`"$widthA`" customWidth=`"1`"/><col min=`"2`" max=`"3`" width=`"11`" customWidth=`"1`"/>"
  if ($def.text) { $cols += '<col min="4" max="4" width="60" customWidth="1"/>' }
  $dim = if ($def.text) { "A1:D$r" } else { "A1:C$r" }
  $parts["xl/worksheets/sheet$sn.xml"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">' +
    "<dimension ref=`"$dim`"/><sheetViews><sheetView workbookViewId=`"0`" showGridLines=`"0`"/></sheetViews><sheetFormatPr defaultRowHeight=`"16`"/><cols>$cols</cols><sheetData>$($xml -join '')</sheetData><pageMargins left=`"0.7`" right=`"0.7`" top=`"0.75`" bottom=`"0.75`" header=`"0.3`" footer=`"0.3`"/><drawing r:id=`"rId1`"/></worksheet>"
  $parts["xl/worksheets/_rels/sheet$sn.xml.rels"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
    "<Relationship Id=`"rId1`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing`" Target=`"../drawings/drawing$sn.xml`"/></Relationships>"
  $c0 = if ($def.text) { 5 } else { 4 }
  $parts["xl/drawings/drawing$sn.xml"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:c="http://schemas.openxmlformats.org/drawingml/2006/chart">' +
    "<xdr:twoCellAnchor editAs=`"oneCell`"><xdr:from><xdr:col>$c0</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>4</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from><xdr:to><xdr:col>$($c0 + 9)</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>24</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:to>" +
    "<xdr:graphicFrame macro=`"`"><xdr:nvGraphicFramePr><xdr:cNvPr id=`"2`" name=`"차트 $sn`"/><xdr:cNvGraphicFramePr/></xdr:nvGraphicFramePr><xdr:xfrm><a:off x=`"0`" y=`"0`"/><a:ext cx=`"0`" cy=`"0`"/></xdr:xfrm><a:graphic><a:graphicData uri=`"http://schemas.openxmlformats.org/drawingml/2006/chart`"><c:chart r:id=`"rId1`"/></a:graphicData></a:graphic></xdr:graphicFrame><xdr:clientData/></xdr:twoCellAnchor></xdr:wsDr>"
  $parts["xl/drawings/_rels/drawing$sn.xml.rels"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
    "<Relationship Id=`"rId1`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/chart`" Target=`"../charts/chart$sn.xml`"/></Relationships>"
  $parts["xl/charts/chart$sn.xml"] = (ChartXml $def $last $def.n)
}

# ---- 응답원본 시트 ----
$rawN = $defs.Count + 1; $sheetNames += '응답원본'
$cl = 'A','B','C','D','E','F','G','H','I','J','K'
$rx = New-Object System.Collections.ArrayList
$hcells = @(); for ($c = 0; $c -lt 11; $c++) { $hcells += (CStr "$($cl[$c])1" ([string]$hdr.($cl[$c])) $S.rawhead) }
[void]$rx.Add((Row 1 $hcells 48))
for ($i = 0; $i -lt $N; $i++) {
  $rr = $i + 2; $row = $d[$i]
  $cells = @((CNum "A$rr" ([string]([double]$row.A).ToString('R', $inv)) $S.dt))
  for ($c = 1; $c -lt 11; $c++) { $v = [string]$row.($cl[$c]); if ($v -ne '') { $cells += (CStr "$($cl[$c])$rr" $v $S.plain) } }
  [void]$rx.Add((Row $rr $cells))
}
$rcols = '<col min="1" max="1" width="17" customWidth="1"/><col min="2" max="11" width="28" customWidth="1"/>'
$parts["xl/worksheets/sheet$rawN.xml"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' +
  "<dimension ref=`"A1:K$($N + 1)`"/><sheetViews><sheetView workbookViewId=`"0`"><pane ySplit=`"1`" topLeftCell=`"A2`" activePane=`"bottomLeft`" state=`"frozen`"/></sheetView></sheetViews><sheetFormatPr defaultRowHeight=`"16`"/><cols>$rcols</cols><sheetData>$($rx -join '')</sheetData><pageMargins left=`"0.7`" right=`"0.7`" top=`"0.75`" bottom=`"0.75`" header=`"0.3`" footer=`"0.3`"/></worksheet>"

# ---- 스타일 ----
$parts['xl/styles.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">' +
  '<numFmts count="1"><numFmt numFmtId="164" formatCode="yyyy\-mm\-dd\ hh:mm"/></numFmts>' +
  '<fonts count="5">' +
  '<font><sz val="10"/><name val="Malgun Gothic"/><family val="2"/></font>' +
  '<font><b/><sz val="13"/><name val="Malgun Gothic"/><family val="2"/></font>' +
  '<font><sz val="10"/><color rgb="FF6B6F73"/><name val="Malgun Gothic"/><family val="2"/></font>' +
  '<font><b/><sz val="10"/><color rgb="FFFFFFFF"/><name val="Malgun Gothic"/><family val="2"/></font>' +
  '<font><b/><sz val="10"/><name val="Malgun Gothic"/><family val="2"/></font></fonts>' +
  '<fills count="5"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>' +
  '<fill><patternFill patternType="solid"><fgColor rgb="FF0E7C86"/><bgColor indexed="64"/></patternFill></fill>' +
  '<fill><patternFill patternType="solid"><fgColor rgb="FFFFF2CC"/><bgColor indexed="64"/></patternFill></fill>' +
  '<fill><patternFill patternType="solid"><fgColor rgb="FFFFFBF0"/><bgColor indexed="64"/></patternFill></fill></fills>' +
  '<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border>' +
  '<border><left style="thin"><color rgb="FFE6DCC6"/></left><right style="thin"><color rgb="FFE6DCC6"/></right><top style="thin"><color rgb="FFE6DCC6"/></top><bottom style="thin"><color rgb="FFE6DCC6"/></bottom><diagonal/></border></borders>' +
  '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>' +
  '<cellXfs count="14">' +
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>' +                                                                                  # 0
  '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>' +                                                                     # 1 title
  '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>' +                                                                     # 2 note
  '<xf numFmtId="0" fontId="3" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center"/></xf>' + # 3 head
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>' +   # 4 text
  '<xf numFmtId="0" fontId="0" fillId="4" borderId="1" xfId="0" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>' + # 5 num
  '<xf numFmtId="9" fontId="0" fillId="4" borderId="1" xfId="0" applyNumberFormat="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="right" vertical="center"/></xf>' + # 6 pct
  '<xf numFmtId="0" fontId="4" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1"/>' +                                                     # 7 bold
  '<xf numFmtId="0" fontId="4" fillId="0" borderId="1" xfId="0" applyFont="1" applyBorder="1"/>' +                                                     # 8 boldnum
  '<xf numFmtId="9" fontId="4" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyBorder="1"/>' +                               # 9 boldpct
  '<xf numFmtId="0" fontId="4" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>' +                                       # 10 base
  '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>' +                                                           # 11 dt
  '<xf numFmtId="0" fontId="3" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment vertical="center" wrapText="1"/></xf>' + # 12 rawhead
  '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf>' +                    # 13 plain
  '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>'

# ---- 통합문서, 관계, 콘텐츠 타입 ----
$sheetsXml = ''; $relsXml = ''; $ct = ''
for ($i = 0; $i -lt $sheetNames.Count; $i++) {
  $n = $i + 1
  $sheetsXml += "<sheet name=`"$(X $sheetNames[$i])`" sheetId=`"$n`" r:id=`"rId$n`"/>"
  $relsXml += "<Relationship Id=`"rId$n`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet`" Target=`"worksheets/sheet$n.xml`"/>"
  $ct += "<Override PartName=`"/xl/worksheets/sheet$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml`"/>"
  if ($n -le $defs.Count) {
    $ct += "<Override PartName=`"/xl/drawings/drawing$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.drawing+xml`"/>"
    $ct += "<Override PartName=`"/xl/charts/chart$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.drawingml.chart+xml`"/>"
  }
}
$stId = $sheetNames.Count + 1
$parts['xl/workbook.xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">' +
  "<bookViews><workbookView activeTab=`"0`"/></bookViews><sheets>$sheetsXml</sheets></workbook>"
$parts['xl/_rels/workbook.xml.rels'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">' +
  $relsXml + "<Relationship Id=`"rId$stId`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles`" Target=`"styles.xml`"/></Relationships>"
$parts['_rels/.rels'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>'
$parts['[Content_Types].xml'] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/>' +
  '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>' + $ct + '</Types>'

# 모든 부품이 올바른 XML 인지 먼저 검사
foreach ($k in $parts.Keys) { try { [void][xml]$parts[$k] } catch { throw "XML 오류: $k : $($_.Exception.Message)" } }

if (Test-Path $Out) { Remove-Item $Out -Force }
$fs = [IO.File]::Open($Out, 'Create'); $zip = New-Object IO.Compression.ZipArchive($fs, 'Create')
$enc = New-Object Text.UTF8Encoding($false)
# [Content_Types].xml 을 맨 앞에
$order = @('[Content_Types].xml') + @($parts.Keys | Where-Object { $_ -ne '[Content_Types].xml' })
foreach ($k in $order) {
  $e = $zip.CreateEntry($k, 'Optimal'); $st = $e.Open(); $b = $enc.GetBytes($parts[$k]); $st.Write($b, 0, $b.Length); $st.Dispose()
}
$zip.Dispose(); $fs.Dispose()
"saved: $Out ($((Get-Item $Out).Length) bytes, 시트 $($sheetNames.Count)개, 차트 $($defs.Count)개)"
