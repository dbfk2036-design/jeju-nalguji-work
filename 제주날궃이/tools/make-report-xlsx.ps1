# report.html 에 들어간 데이터(= docs/설문결과.xlsx 의 응답)를 문항별 시트 + 연결된 차트가 있는 report.xlsx 로 만든다.
param([string]$Html = "report.html", [string]$Out = "report.xlsx")
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$htmlText = [IO.File]::ReadAllText((Join-Path $root $Html), [Text.Encoding]::UTF8)
$m = [regex]::Match($htmlText, 'const DATA = (\{.*?\});\r?\n')
if (-not $m.Success) { throw "DATA not found in $Html" }
$data = $m.Groups[1].Value | ConvertFrom-Json
$rows = @($data.rows); $total = $rows.Count
function Esc($s) { [Security.SecurityElement]::Escape([string]$s) }
function ColL($i) { [string][char](65 + $i) }

$sheets = @()   # @{name; xml; chart}
foreach ($q in $data.questions) {
  $no = [int]$q.no
  # 집계
  $labels = @(); $counts = @()
  if ($q.type -eq 'paragraph') {
    $g = @($rows | ForEach-Object { ([string]$_[$no]).Trim() } | Where-Object { $_ } | Group-Object | Sort-Object Count -Descending)
    foreach ($x in $g) { $labels += $x.Name; $counts += $x.Count }
    $resp = ($counts | Measure-Object -Sum).Sum
  } else {
    foreach ($o in $q.options) {
      $n = 0
      foreach ($r in $rows) { $cell = [string]$r[$no]; if ($q.type -eq 'checkbox') { if ($cell.Contains($o)) { $n++ } } elseif ($cell -eq $o) { $n++ } }
      $labels += $o; $counts += $n
    }
    $resp = $total
  }
  $k = $labels.Count; $first = 4; $last = $first + $k - 1
  $sb = New-Object Text.StringBuilder
  [void]$sb.Append("<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><worksheet xmlns=`"http://schemas.openxmlformats.org/spreadsheetml/2006/main`" xmlns:r=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships`"><cols><col min=`"1`" max=`"1`" width=`"46`" customWidth=`"1`"/><col min=`"2`" max=`"3`" width=`"12`" customWidth=`"1`"/></cols><sheetData>")
  [void]$sb.Append("<row r=`"1`"><c r=`"A1`" s=`"1`" t=`"inlineStr`"><is><t>Q$no. $(Esc $q.title)</t></is></c></row>")
  [void]$sb.Append("<row r=`"2`"><c r=`"A2`" t=`"inlineStr`"><is><t>응답자 수 (고치면 비율이 바뀌어요)</t></is></c><c r=`"B2`"><v>$resp</v></c></row>")
  [void]$sb.Append("<row r=`"3`"><c r=`"A3`" s=`"2`" t=`"inlineStr`"><is><t>보기</t></is></c><c r=`"B3`" s=`"2`" t=`"inlineStr`"><is><t>응답 수</t></is></c><c r=`"C3`" s=`"2`" t=`"inlineStr`"><is><t>비율</t></is></c></row>")
  for ($i = 0; $i -lt $k; $i++) {
    $rn = $first + $i; $p = [math]::Round($counts[$i] / [math]::Max(1, $resp), 6)
    [void]$sb.Append("<row r=`"$rn`"><c r=`"A$rn`" t=`"inlineStr`"><is><t>$(Esc $labels[$i])</t></is></c><c r=`"B$rn`"><v>$($counts[$i])</v></c><c r=`"C$rn`" s=`"3`"><f>B$rn/`$B`$2</f><v>$p</v></c></row>")
  }
  $tn = $last + 1; $sum = ($counts | Measure-Object -Sum).Sum
  [void]$sb.Append("<row r=`"$tn`"><c r=`"A$tn`" s=`"2`" t=`"inlineStr`"><is><t>합계</t></is></c><c r=`"B$tn`" s=`"2`"><f>SUM(B${first}:B$last)</f><v>$sum</v></c></row>")
  [void]$sb.Append("</sheetData><drawing r:id=`"rId1`"/></worksheet>")
  $type = switch ($no) { { $_ -in 2, 6 } { 'pie' } { $_ -in 1, 3, 9 } { 'col' } default { 'bar' } }
  $sheets += @{ name = "Q$no"; xml = $sb.ToString(); type = $type; first = $first; last = $last; title = "Q$no. $($q.title)"; labels = $labels; counts = $counts; k = $k }
}

function ChartXml($s) {
  $sn = "'$($s.name)'"
  $catRef = "$sn!`$A`$$($s.first):`$A`$$($s.last)"; $valRef = "$sn!`$B`$$($s.first):`$B`$$($s.last)"
  $cat = "<c:cat><c:strRef><c:f>$catRef</c:f><c:strCache><c:ptCount val=`"$($s.k)`"/>" + (($s.labels | ForEach-Object -Begin { $i = 0 } -Process { "<c:pt idx=`"$i`"><c:v>$(Esc $_)</c:v></c:pt>"; $i++ }) -join '') + "</c:strCache></c:strRef></c:cat>"
  $val = "<c:val><c:numRef><c:f>$valRef</c:f><c:numCache><c:formatCode>General</c:formatCode><c:ptCount val=`"$($s.k)`"/>" + (($s.counts | ForEach-Object -Begin { $i = 0 } -Process { "<c:pt idx=`"$i`"><c:v>$_</c:v></c:pt>"; $i++ }) -join '') + "</c:numCache></c:numRef></c:val>"
  $tx = "<c:tx><c:strRef><c:f>$sn!`$B`$3</c:f><c:strCache><c:ptCount val=`"1`"/><c:pt idx=`"0`"><c:v>응답 수</c:v></c:pt></c:strCache></c:strRef></c:tx>"
  $palette = @('E8913A', '6FB3AA', '364247', 'B8641A', 'B9C4C6', '8FB8B1', 'D9B382')
  if ($s.type -eq 'pie') {
    $dpts = (0..($s.k - 1) | ForEach-Object { "<c:dPt><c:idx val=`"$_`"/><c:bubble3D val=`"0`"/><c:spPr><a:solidFill><a:srgbClr val=`"$($palette[$_ % 7])`"/></a:solidFill></c:spPr></c:dPt>" }) -join ''
    $plot = "<c:pieChart><c:varyColors val=`"1`"/><c:ser><c:idx val=`"0`"/><c:order val=`"0`"/>$tx$dpts<c:dLbls><c:showLegendKey val=`"0`"/><c:showVal val=`"1`"/><c:showCatName val=`"0`"/><c:showSerName val=`"0`"/><c:showPercent val=`"0`"/><c:showBubbleSize val=`"0`"/><c:showLeaderLines val=`"0`"/></c:dLbls>$cat$val</c:ser><c:firstSliceAng val=`"0`"/></c:pieChart>"
    $legend = "<c:legend><c:legendPos val=`"r`"/><c:overlay val=`"0`"/></c:legend>"
  } else {
    $dir = if ($s.type -eq 'bar') { 'bar' } else { 'col' }
    $catAx = if ($s.type -eq 'bar') { "<c:scaling><c:orientation val=`"maxMin`"/></c:scaling>" } else { "<c:scaling><c:orientation val=`"minMax`"/></c:scaling>" }
    $pos1 = if ($s.type -eq 'bar') { 'l' } else { 'b' }; $pos2 = if ($s.type -eq 'bar') { 't' } else { 'l' }
    $plot = "<c:barChart><c:barDir val=`"$dir`"/><c:grouping val=`"clustered`"/><c:varyColors val=`"0`"/><c:ser><c:idx val=`"0`"/><c:order val=`"0`"/>$tx<c:spPr><a:solidFill><a:srgbClr val=`"E8913A`"/></a:solidFill></c:spPr><c:invertIfNegative val=`"0`"/><c:dLbls><c:showLegendKey val=`"0`"/><c:showVal val=`"1`"/><c:showCatName val=`"0`"/><c:showSerName val=`"0`"/><c:showPercent val=`"0`"/><c:showBubbleSize val=`"0`"/></c:dLbls>$cat$val</c:ser><c:gapWidth val=`"60`"/><c:axId val=`"111`"/><c:axId val=`"222`"/></c:barChart>" +
      "<c:catAx><c:axId val=`"111`"/>$catAx<c:delete val=`"0`"/><c:axPos val=`"$pos1`"/><c:numFmt formatCode=`"General`" sourceLinked=`"0`"/><c:majorTickMark val=`"none`"/><c:minorTickMark val=`"none`"/><c:tickLblPos val=`"nextTo`"/><c:crossAx val=`"222`"/><c:crosses val=`"autoZero`"/><c:auto val=`"1`"/><c:lblAlgn val=`"ctr`"/><c:lblOffset val=`"100`"/><c:noMultiLvlLbl val=`"0`"/></c:catAx>" +
      "<c:valAx><c:axId val=`"222`"/><c:scaling><c:orientation val=`"minMax`"/></c:scaling><c:delete val=`"0`"/><c:axPos val=`"$pos2`"/><c:majorGridlines><c:spPr><a:ln w=`"6350`"><a:solidFill><a:srgbClr val=`"E1E5E1`"/></a:solidFill></a:ln></c:spPr></c:majorGridlines><c:numFmt formatCode=`"General`" sourceLinked=`"0`"/><c:majorTickMark val=`"none`"/><c:minorTickMark val=`"none`"/><c:tickLblPos val=`"nextTo`"/><c:crossAx val=`"111`"/><c:crosses val=`"$(if ($s.type -eq 'bar') { 'max' } else { 'autoZero' })`"/><c:crossBetween val=`"between`"/></c:valAx>"
    $legend = ''
  }
  "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><c:chartSpace xmlns:c=`"http://schemas.openxmlformats.org/drawingml/2006/chart`" xmlns:a=`"http://schemas.openxmlformats.org/drawingml/2006/main`" xmlns:r=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships`"><c:roundedCorners val=`"0`"/><c:chart><c:title><c:tx><c:rich><a:bodyPr/><a:p><a:pPr><a:defRPr sz=`"1200`" b=`"1`"/></a:pPr><a:r><a:rPr lang=`"ko-KR`" sz=`"1200`" b=`"1`"/><a:t>$(Esc $s.title)</a:t></a:r></a:p></c:rich></c:tx><c:overlay val=`"0`"/></c:title><c:autoTitleDeleted val=`"0`"/><c:plotArea><c:layout/>$plot</c:plotArea>$legend<c:plotVisOnly val=`"1`"/><c:dispBlanksAs val=`"gap`"/></c:chart></c:chartSpace>"
}

$ns = 'xmlns="http://schemas.openxmlformats.org/package/2006/relationships"'
$files = [ordered]@{}
$ct = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
$wbSheets = ''; $wbRels = ''
for ($i = 0; $i -lt $sheets.Count; $i++) {
  $n = $i + 1; $s = $sheets[$i]
  $ct += "<Override PartName=`"/xl/worksheets/sheet$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml`"/><Override PartName=`"/xl/drawings/drawing$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.drawing+xml`"/><Override PartName=`"/xl/charts/chart$n.xml`" ContentType=`"application/vnd.openxmlformats-officedocument.drawingml.chart+xml`"/>"
  $wbSheets += "<sheet name=`"$($s.name)`" sheetId=`"$n`" r:id=`"rId$n`"/>"
  $wbRels += "<Relationship Id=`"rId$n`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet`" Target=`"worksheets/sheet$n.xml`"/>"
  $files["xl/worksheets/sheet$n.xml"] = $s.xml
  $files["xl/worksheets/_rels/sheet$n.xml.rels"] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships $ns><Relationship Id=`"rId1`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing`" Target=`"../drawings/drawing$n.xml`"/></Relationships>"
  $files["xl/drawings/drawing$n.xml"] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><xdr:wsDr xmlns:xdr=`"http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing`" xmlns:a=`"http://schemas.openxmlformats.org/drawingml/2006/main`"><xdr:twoCellAnchor><xdr:from><xdr:col>4</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>1</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:from><xdr:to><xdr:col>14</xdr:col><xdr:colOff>0</xdr:colOff><xdr:row>22</xdr:row><xdr:rowOff>0</xdr:rowOff></xdr:to><xdr:graphicFrame macro=`"`"><xdr:nvGraphicFramePr><xdr:cNvPr id=`"2`" name=`"Chart $n`"/><xdr:cNvGraphicFramePr/></xdr:nvGraphicFramePr><xdr:xfrm><a:off x=`"0`" y=`"0`"/><a:ext cx=`"0`" cy=`"0`"/></xdr:xfrm><a:graphic><a:graphicData uri=`"http://schemas.openxmlformats.org/drawingml/2006/chart`"><c:chart xmlns:c=`"http://schemas.openxmlformats.org/drawingml/2006/chart`" xmlns:r=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships`" r:id=`"rId1`"/></a:graphicData></a:graphic></xdr:graphicFrame><xdr:clientData/></xdr:twoCellAnchor></xdr:wsDr>"
  $files["xl/drawings/_rels/drawing$n.xml.rels"] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships $ns><Relationship Id=`"rId1`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/chart`" Target=`"../charts/chart$n.xml`"/></Relationships>"
  $files["xl/charts/chart$n.xml"] = ChartXml $s
}
$ct += '</Types>'
$sn1 = $sheets.Count + 1
$wbRels += "<Relationship Id=`"rId$sn1`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles`" Target=`"styles.xml`"/>"
$files["[Content_Types].xml"] = $ct
$files["_rels/.rels"] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships $ns><Relationship Id=`"rId1`" Type=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument`" Target=`"xl/workbook.xml`"/></Relationships>"
$files["xl/workbook.xml"] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><workbook xmlns=`"http://schemas.openxmlformats.org/spreadsheetml/2006/main`" xmlns:r=`"http://schemas.openxmlformats.org/officeDocument/2006/relationships`"><sheets>$wbSheets</sheets></workbook>"
$files["xl/_rels/workbook.xml.rels"] = "<?xml version=`"1.0`" encoding=`"UTF-8`" standalone=`"yes`"?><Relationships $ns>$wbRels</Relationships>"
$files["xl/styles.xml"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="Malgun Gothic"/></font><font><b/><sz val="11"/><name val="Malgun Gothic"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFEEF0EC"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/><xf numFmtId="10" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs></styleSheet>'

$outPath = Join-Path $root $Out
if (Test-Path $outPath) { Remove-Item $outPath }
$zip = [IO.Compression.ZipFile]::Open($outPath, 'Create')
$enc = New-Object Text.UTF8Encoding($false)
foreach ($kv in $files.GetEnumerator()) {
  $e = $zip.CreateEntry($kv.Key); $st = $e.Open(); $b = $enc.GetBytes($kv.Value); $st.Write($b, 0, $b.Length); $st.Close()
}
$zip.Dispose()
"created: $Out (시트 $($sheets.Count)개, 응답 ${total}개)"
