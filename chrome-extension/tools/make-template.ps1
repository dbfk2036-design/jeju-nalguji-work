# 엑셀 설문 양식(설문양식.xlsx) 생성 스크립트
# 사용: powershell -ExecutionPolicy Bypass -File tools\make-template.ps1 -Out template\survey-template.xlsx
param([string]$Out = "template\survey-template.xlsx", [string]$FromMd = "")
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function X([string]$s){ if($null -eq $s){return ''}; return [Security.SecurityElement]::Escape($s) }
function ColName([int]$i){ $n=''; $i++; while($i -gt 0){ $m=($i-1)%26; $n=[char](65+$m)+$n; $i=[math]::Floor(($i-1)/26) }; return $n }

$MAXOPT = 12
$headers = @('구분','번호','내용 (폼 제목 / 설명 / 섹션 이름 / 질문)','유형','필수','최대선택') + (1..$MAXOPT | ForEach-Object { "보기$_" })

# 구분, 번호, 내용, 유형, 필수, 최대선택, 보기...
$rows = New-Object System.Collections.ArrayList
function AddRow($k,$no,$t,$ty,$rq,$mx,$opts){ [void]$script:rows.Add(@($k,$no,$t,$ty,$rq,$mx) + @($opts)) }
AddRow '폼제목' '' '제주 여행자 불편 사항 설문' '' '' '' @()
AddRow '폼설명' '' ("안녕하세요. 제주 여행 중 겪는 불편을 알아보고, 여행자에게 꼭 필요한 앱을 만들기 위한 설문입니다." + "`n" + "응답은 약 3분 걸리며, 개인을 식별하는 정보는 수집하지 않습니다.") '' '' '' @()
AddRow '섹션' '' '1부. 기본 정보' '' '' '' @()
AddRow '질문' '1' '연령대를 선택해 주세요.' '객관식' '예' '' @('10대 이하','20대','30대','40대','50대','60대 이상')
AddRow '질문' '2' '누구와 함께 여행 중이신가요?' '객관식' '예' '' @('혼자','연인 / 친구','가족 (아이 동반)','가족 (성인 가족)','단체 / 모임')
AddRow '섹션' '' '2부. 여행 중 불편 사항' '' '' '' @()
AddRow '질문' '3' '제주에서 주로 이용하는 이동 수단은 무엇인가요?' '객관식' '예' '' @('렌터카','택시','버스 (시내·시외)','자전거 / 전동킥보드','도보','기타')
AddRow '질문' '4' '이동할 때 가장 불편한 점은 무엇인가요?' '체크박스' '예' '2' @('버스 배차 간격이 길고 도착 시간을 알기 어렵다','택시를 잡기 어렵거나 오래 걸린다','주차 공간 찾기가 어렵다','관광지 간 거리가 멀어 일정 짜기 어렵다','길 찾기가 부정확하거나 헷갈린다','특별히 불편한 점 없음')
AddRow '질문' '5' '여행 정보를 찾을 때 가장 불편한 점은 무엇인가요?' '체크박스' '예' '2' @('정보가 여러 앱·사이트에 흩어져 있다','후기·정보가 광고성이거나 믿기 어렵다','운영시간·휴무일 등 최신 정보가 맞지 않는다','내 일정과 취향에 맞는 장소를 고르기 어렵다','한국어 외 언어 정보가 부족하다','특별히 불편한 점 없음')
AddRow '질문' '6' '식당·카페를 이용할 때 가장 불편한 점은 무엇인가요?' '객관식' '예' '' @('대기 시간이 길다','예약 방법이 번거롭다','가격이 비싸거나 메뉴 가격 정보를 알기 어렵다','휴무·브레이크타임 때문에 헛걸음한다','혼자 먹기 어려운 메뉴가 많다','특별히 불편한 점 없음')
AddRow '질문' '7' '날씨나 현지 상황 때문에 일정이 틀어진 경험이 있나요?' '객관식' '예' '' @('자주 있다 (비·바람·안개 등)','가끔 있다','거의 없다','전혀 없다')
AddRow '질문' '8' '여행 중 비상 상황(분실, 응급, 차량 고장 등)에서 대처하기 어려웠던 적이 있나요?' '객관식' '예' '' @('있다 — 도움받을 곳을 몰라 당황했다','있다 — 해결은 했지만 오래 걸렸다','없지만 걱정된 적은 있다','없다')
AddRow '질문' '9' '여행 앱에 가장 있었으면 하는 기능은 무엇인가요?' '체크박스' '예' '2' @('실시간 버스·교통 정보','날씨에 따른 일정 추천','지도 기반 관광지·맛집 통합 검색','실시간 혼잡도·대기 현황','다국어 지원 / 통역','응급·분실 시 도움받을 곳 안내','기타')
AddRow '섹션' '' '3부. 자유 의견' '' '' '' @()
AddRow '질문' '10' '제주 여행 중 겪은 가장 불편했던 경험과, 앱이 있었다면 어떻게 해결해 주길 바라는지 자유롭게 적어 주세요.' '장문형' '아니오' '' @()

# ── -FromMd 가 주어지면 예시 대신 마크다운(설문지.md)을 엑셀 행으로 변환 ──
if ($FromMd) {
  $rows.Clear()
  $md = [IO.File]::ReadAllText((Resolve-Path $FromMd).Path, [Text.Encoding]::UTF8) -replace "^\uFEFF",''
  $lines = $md -split "\r?\n"
  $title=''; $desc=@(); $state='intro'; $cur=$null; $items=New-Object System.Collections.ArrayList
  function FlushQ(){ if($script:cur){ [void]$script:items.Add($script:cur); $script:cur=$null } }
  foreach($raw in $lines){
    $line=$raw.Trim()
    if($line -match '^#\s+(.+)$' -and -not $title){ $title=($Matches[1] -replace '\*\*',''); continue }
    if($line -match '^##\s+(.+)$'){ FlushQ; $state='body'; [void]$items.Add(@{k='sec';t=($Matches[1] -replace '\*\*','').Trim()}); continue }
    if($line -match '^\*\*\s*Q\s*(\d+)\s*[.)]\s*(.+?)\s*$'){
      FlushQ; $state='body'
      $t=($Matches[2] -replace '\*\*','').Trim(); $no=$Matches[1]; $mx=''
      if($t -match '\(?\s*최대\s*(\d+)\s*개[^)]*\)?'){ $mx=$Matches[1]; $t=($t -replace '\s*\(\s*최대\s*\d+\s*개[^)]*\)','').Trim() }
      $script:cur=@{k='q';no=$no;t=$t;mx=$mx;o=New-Object System.Collections.ArrayList}; continue }
    if($line -match '^[-*]\s+(.+)$' -and $script:cur){ $o=($Matches[1] -replace '\*\*','').Trim(); $o=$o -replace '^[①-⑳]\s*',''; $o=$o -replace '^\(?\d{1,2}[.)]\s+',''; if($o){ [void]$script:cur.o.Add($o) }; continue }
    if($state -eq 'intro'){ if($line -eq '---'){ $state='body'; continue }; if($line){ $desc += ($line -replace '\*\*','') } }
  }
  FlushQ
  AddRow '폼제목' '' $title '' '' '' @()
  if($desc.Count){ AddRow '폼설명' '' ($desc -join "`n") '' '' '' @() }
  foreach($it in $items){
    if($it.k -eq 'sec'){ AddRow '섹션' '' $it.t '' '' '' @() }
    else {
      $opts=@($it.o)
      if($opts.Count -eq 0){ $ty='장문형'; $rq='아니오' } elseif($it.mx){ $ty='체크박스'; $rq='예' } else { $ty='객관식'; $rq='예' }
      AddRow '질문' $it.no $it.t $ty $rq $it.mx $opts
    }
  }
}

function CellXml($r,$c,$text,$style){
  $ref = (ColName $c) + $r
  if([string]::IsNullOrEmpty($text)){ if($style){ return "<c r=`"$ref`" s=`"$style`"/>" } else { return '' } }
  $sAttr = if($style){ " s=`"$style`"" } else { '' }
  return "<c r=`"$ref`" t=`"inlineStr`"$sAttr><is><t xml:space=`"preserve`">$(X $text)</t></is></c>"
}
function RowXml($r,$vals,$style){
  $cells = for($c=0;$c -lt $vals.Count;$c++){ CellXml $r $c ([string]$vals[$c]) $style }
  return "<row r=`"$r`">$($cells -join '')</row>"
}

# ── sheet1: 설문 ──
$sd = New-Object Text.StringBuilder
[void]$sd.Append((RowXml 1 $headers 1))
$ri = 2
foreach($row in $rows){ [void]$sd.Append((RowXml $ri $row 2)); $ri++ }
$widths = @(9,6,60,10,7,9) + (1..$MAXOPT | ForEach-Object { 26 })
$cols = -join (0..($widths.Count-1) | ForEach-Object { "<col min=`"$($_+1)`" max=`"$($_+1)`" width=`"$($widths[$_])`" customWidth=`"1`"/>" })
$sheet1 = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0" tabSelected="1"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>$cols</cols><sheetData>$($sd.ToString())</sheetData><dataValidations count="3"><dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="A2:A500"><formula1>"폼제목,폼설명,섹션,질문"</formula1></dataValidation><dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="D2:D500"><formula1>"객관식,체크박스,장문형,단답형"</formula1></dataValidation><dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="E2:E500"><formula1>"예,아니오"</formula1></dataValidation></dataValidations></worksheet>
"@

# ── sheet2: 작성 방법 ──
$guide = @(
 '엑셀 설문 양식 작성 방법',
 '',
 '1. "설문" 시트의 예시를 지우거나 고쳐서 내 설문을 만드세요. 한 줄이 한 항목입니다. (맨 윗 제목 줄은 지우지 마세요)',
 '2. 구분: 폼제목 / 폼설명 / 섹션 / 질문 중에서 고릅니다.',
 '     - 폼제목, 폼설명: 구글 폼 맨 위 제목과 설명입니다. (각 1줄, 없어도 됩니다)',
 '     - 섹션: 설문을 나누는 페이지 제목입니다. (예: 1부. 기본 정보)',
 '     - 질문: 질문 한 개입니다.',
 '3. 번호: 질문 번호(1, 2, 3 …). 비워 두면 자동으로 매깁니다.',
 '4. 내용: 제목/설명/섹션 이름/질문 문장을 적습니다.',
 '5. 유형 (질문만): 객관식(하나만 선택) / 체크박스(여러 개 선택) / 장문형(길게 쓰기) / 단답형(짧게 쓰기). 비워 두면, 보기가 있으면 객관식, 없으면 장문형으로 봅니다.',
 '6. 필수 (질문만): 예 / 아니오. 비워 두면 객관식·체크박스는 예, 장문형·단답형은 아니오입니다.',
 '7. 최대선택 (체크박스만): 고를 수 있는 최대 개수. 적으면 질문 뒤에 "(최대 N개 선택)" 안내가 붙습니다.',
 '8. 보기1 ~ 보기12 (객관식·체크박스만): 선택지를 왼쪽부터 차례로 적습니다. 빈 칸이 있으면 거기서 끝난 것으로 봅니다.',
 '',
 '완성하면 파일을 저장(.xlsx)하고, 구글 폼 편집 화면의 [📋 설문 입력] 패널에서 이 파일을 선택하세요.',
 '(엑셀 대신 .csv 로 저장해도 됩니다. 글자는 UTF-8 로 저장해야 한글이 깨지지 않습니다.)'
)
$gd = New-Object Text.StringBuilder
for($i=0;$i -lt $guide.Count;$i++){ [void]$gd.Append((RowXml ($i+1) @($guide[$i]) $(if($i -eq 0){1}else{0}))) }
$sheet2 = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><cols><col min="1" max="1" width="120" customWidth="1"/></cols><sheetData>$($gd.ToString())</sheetData></worksheet>
"@

$contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>'
$rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>'
$workbook = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets><sheet name="설문" sheetId="1" r:id="rId1"/><sheet name="작성 방법" sheetId="2" r:id="rId2"/></sheets></workbook>'
$wbRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet2.xml"/><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>'
$styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><fonts count="2"><font><sz val="11"/><name val="맑은 고딕"/></font><font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="맑은 고딕"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FF0E7C86"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="3"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf></cellXfs></styleSheet>'

$outPath = [IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
New-Item -ItemType Directory -Force (Split-Path $outPath) | Out-Null
if(Test-Path $outPath){ Remove-Item $outPath -Force }
$zip = [IO.Compression.ZipFile]::Open($outPath,'Create')
$enc = New-Object Text.UTF8Encoding($false)
function AddEntry($name,$text){ $e=$zip.CreateEntry($name,[IO.Compression.CompressionLevel]::Optimal); $s=$e.Open(); $b=$enc.GetBytes($text); $s.Write($b,0,$b.Length); $s.Close() }
AddEntry '[Content_Types].xml' $contentTypes
AddEntry '_rels/.rels' $rels
AddEntry 'xl/workbook.xml' $workbook
AddEntry 'xl/_rels/workbook.xml.rels' $wbRels
AddEntry 'xl/styles.xml' $styles
AddEntry 'xl/worksheets/sheet1.xml' $sheet1
AddEntry 'xl/worksheets/sheet2.xml' $sheet2
$zip.Dispose()
"created: $outPath ($((Get-Item $outPath).Length) bytes, rows=$($rows.Count))"
