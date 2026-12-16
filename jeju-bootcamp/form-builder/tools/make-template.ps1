# 엑셀 설문 양식(설문양식.xlsx) 생성 스크립트
# 사용 (form-builder 폴더에서):
#   powershell -ExecutionPolicy Bypass -File tools\make-template.ps1 -Out template\survey-template.xlsx
# 열: 문항 번호 | 문항 유형(객관식/체크박스/척도/단답/장문) | 질문 | 선택지(쉼표로 구분) | 필수 여부
param([string]$Out = "template\survey-template.xlsx", [string]$RowsJson = "")
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

function X([string]$s){ if($null -eq $s){return ''}; return [Security.SecurityElement]::Escape($s) }
function ColName([int]$i){ $n=''; $i++; while($i -gt 0){ $m=($i-1)%26; $n=[char](65+$m)+$n; $i=[math]::Floor(($i-1)/26) }; return $n }

$headers = @('문항 번호','문항 유형','질문','선택지 (쉼표로 구분)','필수 여부')

# 작성 예시 2줄 (지우고 내 설문을 적으세요)
$rows = @(
  ,@('1','객관식','이번 여행에서 가장 불편했던 점은 무엇인가요?','이동이 힘들다, 갈 곳 정보를 찾기 어렵다, 비 대비가 번거롭다, 기타','예')
  ,@('2','체크박스','다시 방문하고 싶게 만드는 것을 모두 골라 주세요.','우비 무료 대여, 날씨 도장 모으기, 다음 여행 쿠폰','아니오')
)

# -RowsJson 파일이 주어지면 예시 대신 그 내용(배열의 배열: 번호,유형,질문,선택지,필수)을 넣음
if ($RowsJson) { $rows = @(); foreach ($r in (Get-Content -Raw -Encoding UTF8 $RowsJson | ConvertFrom-Json)) { $v = if ($r.PSObject.Properties['value']) { $r.value } else { $r }; $rows += ,@($v) } }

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
$widths = @(10,14,56,60,10)
$cols = -join (0..($widths.Count-1) | ForEach-Object { "<col min=`"$($_+1)`" max=`"$($_+1)`" width=`"$($widths[$_])`" customWidth=`"1`"/>" })
$sheet1 = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetViews><sheetView workbookViewId="0" tabSelected="1"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews><cols>$cols</cols><sheetData>$($sd.ToString())</sheetData><dataValidations count="2"><dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="B2:B500"><formula1>"객관식,체크박스,척도,단답,장문"</formula1></dataValidation><dataValidation type="list" allowBlank="1" showErrorMessage="1" sqref="E2:E500"><formula1>"예,아니오"</formula1></dataValidation></dataValidations></worksheet>
"@

# ── sheet2: 작성 방법 ──
$guide = @(
 '엑셀 설문 양식 작성 방법',
 '',
 '1. "설문" 시트의 예시 2줄을 지우거나 고쳐서 내 설문을 만드세요. 한 줄이 문항 하나입니다. (맨 윗 제목 줄은 지우지 마세요)',
 '2. 문항 번호: 1, 2, 3 … 비워 두면 위에서부터 자동으로 매깁니다. 질문 앞에 "Q1." 처럼 붙어서 폼에 들어갑니다.',
 '3. 문항 유형: 목록에서 고릅니다.',
 '     - 객관식: 하나만 선택   - 체크박스: 여러 개 선택   - 단답: 짧은 글   - 장문: 긴 글   - 척도: 1~5 점수 같은 선형 배율',
 '     - 섹션: 설문을 나누는 페이지 제목입니다. "질문" 칸에 섹션 이름을 적습니다. (선택 사항)',
 '     - 비워 두면: 선택지가 있으면 객관식, 없으면 장문으로 봅니다.',
 '4. 질문: 질문 문장입니다.',
 '5. 선택지: 객관식·체크박스는 쉼표(,)로 구분해 한 칸에 적습니다.  예)  매우 그렇다, 그렇다, 보통이다, 아니다',
 '     - 선택지 안에는 쉼표를 쓸 수 없습니다. 필요하면 ·  또는 /  로 바꿔 쓰세요.',
 '     - 단답·장문은 비워 둡니다.',
 '     - 척도는 "1~5" 처럼 범위를 적습니다. (최소 0 또는 1, 최대 2~10)  라벨을 붙이려면 뒤에 왼쪽 끝, 오른쪽 끝 이름을 적습니다.',
 '         예)  1~5, 전혀 그렇지 않다, 매우 그렇다',
 '6. 필수 여부: 예 / 아니오. 비워 두면 객관식·체크박스·척도는 예, 단답·장문은 아니오입니다.',
 '7. 체크박스 질문에 "(최대 2개 선택)" 처럼 쓰면 체크박스로 인식하고, 그 문구는 질문에 그대로 남습니다.',
 '',
 '완성하면 파일을 저장(.xlsx)하고, 구글 폼 편집 화면의 [폼 빌더] 패널에서 이 파일을 선택하세요.',
 '(엑셀 대신 .csv 로 저장해도 됩니다. 글자는 UTF-8 로 저장해야 한글이 깨지지 않습니다.)'
)
$gd = New-Object Text.StringBuilder
for($i=0;$i -lt $guide.Count;$i++){ [void]$gd.Append((RowXml ($i+1) @($guide[$i]) $(if($i -eq 0){1}else{0}))) }
$sheet2 = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><cols><col min="1" max="1" width="130" customWidth="1"/></cols><sheetData>$($gd.ToString())</sheetData></worksheet>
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
