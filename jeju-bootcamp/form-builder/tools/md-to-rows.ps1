# 설문지.md → make-template.ps1 -RowsJson 용 JSON (번호, 유형, 질문, 선택지, 필수)
# 사용: powershell -File tools\md-to-rows.ps1 -Md <설문지.md> -Json <출력.json>
param([string]$Md, [string]$Json)
$text = [IO.File]::ReadAllText((Resolve-Path $Md).Path, [Text.Encoding]::UTF8)
$rows = New-Object System.Collections.ArrayList
$cur = $null
function Flush {
  if ($script:cur) {
    $c = $script:cur; $opts = @($c.o)
    $type = if ($c.free) { '장문' } elseif ($c.t -match '최대\s*\d+\s*개|복수') { '체크박스' } else { '객관식' }
    $title = $c.q
    if ($type -eq '체크박스' -and $c.t -match '최대\s*(\d+)\s*개' -and $title -notmatch '최대') { $title += ' (최대 ' + $Matches[1] + '개 선택)' }
    $req = if ($c.free) { '아니오' } else { '예' }
    [void]$script:rows.Add(@([string]$c.no, $type, $title, ($opts -join ', '), $req))
    $script:cur = $null
  }
}
foreach ($raw in ($text -split "\r?\n")) {
  $l = $raw.Trim()
  if ($l -match '^##\s+(.+)$') { Flush; [void]$rows.Add(@('', '섹션', $Matches[1].Trim(), '', '')); continue }
  if ($l -match '^\*\*Q\s*(\d+)\.\s*(.+?)\*\*\s*(?:\((.+?)\))?\s*$') {
    Flush
    $t = [string]$Matches[3]
    $script:cur = @{ no = $Matches[1]; q = $Matches[2].Trim(); t = $t; free = ($t -match '주관식'); o = New-Object System.Collections.ArrayList }
    continue
  }
  if ($l -match '^-\s+(.+)$' -and $script:cur) {
    $o = $Matches[1].Trim() -replace '^[①-⑳]\s*', ''
    $o = $o -replace '\s*,\s*', '·'   # 선택지 안의 쉼표는 구분자와 겹치므로 가운뎃점으로
    [void]$script:cur.o.Add($o)
  }
}
Flush
$out = $rows | ForEach-Object { , $_ }
[IO.File]::WriteAllText([IO.Path]::GetFullPath($Json), (ConvertTo-Json -InputObject @($out) -Depth 4), (New-Object Text.UTF8Encoding($false)))
"rows: $($rows.Count)"
