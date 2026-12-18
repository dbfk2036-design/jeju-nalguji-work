# 내 컴퓨터에서만 쓰는 AI 추천 테스트 서버 (인터넷으로 아무것도 보내지 않아요)
#
# 하는 일
#   1) 앱 파일(-Root)을 http://localhost:<포트>/ 로 보여 줘요.
#   2) /config.js 요청에는 저장소의 config.js에 테스트용 설정(AI: /recommend, 의견: /feedback)을 덧붙여 돌려줘요.
#      → 저장소의 config.js 파일 자체는 바뀌지 않아요.
#   3) 앱이 /recommend 로 보낸 요청({system, input})을 -Queue 폴더에 req-<번호>.json 으로 저장하고,
#      같은 폴더에 res-<번호>.json 이 생길 때까지 기다렸다가 그 내용을 앱에 돌려줘요.
#      res 파일은 'AI 역할을 맡은 하위 에이전트'가 써 줘요.  (-AiMode mock 이면 AI는 연습용 그대로)
#   3-2) 오름 도우미(챗봇): 앱이 /chat 으로 보낸 {system, question} 을 같은 방식으로 chat-req-<번호>.json 에 저장하고,
#      chat-res-<번호>.txt (답하는 글 한 덩어리) 가 생기면 돌려줘요. 답은 '챗봇 역할을 맡은 하위 에이전트'가 oreums.json만 보고 써요.
#   4) /feedback : 여러 사람의 👍/👎를 이름 없이 모아요 (-Queue 폴더의 feedback.json).
#      GET  → 오름별 모음 { 오름: { up, down, why:{hard,far,view,wrong}, by:{가족:{up,down}} } }
#      POST → { 오름, 새의견:{v,why,who}|null, 지난의견:{v,why,who}|null } 를 더하고 빼서 저장한 뒤 모음을 돌려줘요.
#      실제 서버라면 여기에 요청 횟수 제한(같은 사람이 수백 번 누르기 막기)을 꼭 더해야 해요.
# 쓰는 법: powershell -NoProfile -File ai-test-server.ps1 -Root <app 폴더> -Queue <빈 폴더> [-Port 8770] [-AiMode proxy|mock] [-MinVotes 3]
param([string]$Root, [string]$Queue, [string]$Data = '', [int]$Port = 8770, [int]$WaitSec = 150, [ValidateSet('proxy','mock')][string]$AiMode = 'proxy', [int]$MinVotes = 3)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Queue | Out-Null
if (-not $Data) { $Data = Join-Path (Split-Path $Root -Parent) 'server-data' }
New-Item -ItemType Directory -Force $Data | Out-Null
$utf8 = New-Object Text.UTF8Encoding($false)
$types = @{ '.html'='text/html; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.js'='text/javascript; charset=utf-8'; '.json'='application/json; charset=utf-8'; '.md'='text/plain; charset=utf-8' }
# 저장소의 config.js를 그대로 쓰고, 테스트에 필요한 값만 뒤에 덧붙여 바꿔요 (저장소 파일은 안 바뀜)
$testConfig = [IO.File]::ReadAllText((Join-Path $Root 'config.js'), $utf8) + "`n/* ── 테스트 서버가 덧붙인 설정 ── */`n"
if ($AiMode -eq 'proxy') { $testConfig += "Object.assign(window.AI_CONFIG, { mode:'proxy', endpoint:'/recommend', timeoutMs:" + ($WaitSec * 1000 - 5000) + " });`n" }
if ($AiMode -eq 'proxy') { $testConfig += "Object.assign(window.CHAT_CONFIG, { mode:'proxy', endpoint:'/chat', timeoutMs:" + ($WaitSec * 1000 - 5000) + ", courseTimeoutMs:40000 });`n" }
$testConfig += "window.AUTH_CONFIG = { endpoint:'/auth', recordsEndpoint:'/records', recsEndpoint:'/recs', adminEndpoint:'/admin' };`n"
$testConfig += "window.FEEDBACK_CONFIG = Object.assign(window.FEEDBACK_CONFIG||{}, { mode:'server', endpoint:'/feedback', minVotes:$MinVotes });`n"
Add-Type -AssemblyName System.Web.Extensions
$json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
$fbFile = Join-Path $Queue 'feedback.json'
function Load-Feedback { if (Test-Path $fbFile) { $d = $json.DeserializeObject([IO.File]::ReadAllText($fbFile, $utf8)); if ($d) { return $d } }; return (New-Object 'System.Collections.Generic.Dictionary[string,object]') }
function Add-Vote($agg, [string]$name, $vote, [int]$sign) {
  if (-not $vote) { return }
  $v = [string]$vote['v']; if ($v -ne 'up' -and $v -ne 'down') { return }
  if (-not $agg.ContainsKey($name)) { $agg[$name] = @{ up = 0; down = 0; why = @{}; by = @{} } }
  $e = $agg[$name]
  $e[$v] = [math]::Max(0, [int]$e[$v] + $sign)
  $why = [string]$vote['why']
  if ($why -in @('hard','far','view','wrong')) { $e['why'][$why] = [math]::Max(0, [int]$e['why'][$why] + $sign) }
  $who = [string]$vote['who']
  if ($who -in @('가족','커플','친구','혼자')) {
    if (-not $e['by'].ContainsKey($who)) { $e['by'][$who] = @{ up = 0; down = 0 } }
    $e['by'][$who][$v] = [math]::Max(0, [int]$e['by'][$who][$v] + $sign)
  }
}
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("http://localhost:$Port/")
$l.Start()
Write-Host "테스트 서버 시작: http://localhost:$Port/index.html  (요청 폴더: $Queue)"
function Send($c, [int]$code, [string]$type, [byte[]]$bytes){
  $c.Response.StatusCode = $code; $c.Response.ContentType = $type
  $c.Response.OutputStream.Write($bytes, 0, $bytes.Length); $c.Response.Close()
}
# ── 가입·로그인·기록 (자세한 설명은 docs/로그인.md) ─────────────────────────────
#   가입자: <Data>/users.json  — 아이디와 '비밀번호 해시'만 들어가요 (이름·전화번호·이메일은 받지 않아요)
#   기록 : <Data>/records.json — 로그인해서 쓴 사람만, 그 사람 아이디 아래에 쌓여요
#   이 두 파일은 .gitignore 로 GitHub에 올라가지 않게 막아 놨어요. (-Data 기본값: app 폴더 옆의 server-data)
$AuthIter = 150000
$usersFile = Join-Path $Data 'users.json'; $recFile = Join-Path $Data 'records.json'
$Sessions = @{}                      # 토큰 → @{id; until}   (서버를 끄면 로그인도 풀려요)
$Fails = @{}                         # 아이디 → @{n; until}  (비밀번호 틀림 5번이면 1분 잠금)
function Load-Json($file) { if (Test-Path $file) { $d = $json.DeserializeObject([IO.File]::ReadAllText($file, $utf8)); if ($d) { return $d } }; return (New-Object 'System.Collections.Generic.Dictionary[string,object]') }
function Save-Json($file, $obj) { $tmp = "$file.tmp"; [IO.File]::WriteAllText($tmp, $json.Serialize($obj), $utf8); Move-Item $tmp $file -Force }
function New-Hash([string]$pw, [byte[]]$salt, [int]$iter) {
  try { $k = New-Object Security.Cryptography.Rfc2898DeriveBytes($pw, $salt, $iter, [Security.Cryptography.HashAlgorithmName]::SHA256) }
  catch { $k = New-Object Security.Cryptography.Rfc2898DeriveBytes($pw, $salt, $iter) }
  return [Convert]::ToBase64String($k.GetBytes(32))
}
function Same-Text([string]$a, [string]$b) { if ($a.Length -ne $b.Length) { return $false }; $d = 0; for ($i = 0; $i -lt $a.Length; $i++) { $d = $d -bor ([int][char]$a[$i] -bxor [int][char]$b[$i]) }; return ($d -eq 0) }
function Auth-User($c) {
  $h = [string]$c.Request.Headers['Authorization']; if (-not $h.StartsWith('Bearer ')) { return $null }
  $t = $h.Substring(7); $s = $Sessions[$t]; if (-not $s) { return $null }
  if ((Get-Date) -gt $s.until) { $Sessions.Remove($t); return $null }
  return $s.id
}
function Read-Body($c) { $b = (New-Object IO.StreamReader($c.Request.InputStream, $utf8)).ReadToEnd(); if ($b.Length -gt 6000) { return $null }; try { return $json.DeserializeObject($b) } catch { return $null } }
function Send-Json($c, [int]$code, $obj) { Send $c $code 'application/json; charset=utf-8' ($utf8.GetBytes($json.Serialize($obj))) }
# ── 추천 기록·관리자 (docs/관리자.md) ──────────────────────────────────────────
$recsFile = Join-Path $Data 'recommendations.json'      # 로그인한 사람의 추천 기록 (아이디별)
$adminLog = Join-Path $Data 'admin-log.json'            # 관리자가 한 일 (관리자 화면에서도 지울 수 없어요)
$overFile = Join-Path $Data 'data-overrides.json'       # 서비스 데이터 수정값 (원본 json은 그대로 두고, 이 값을 덧씌워 보여 줘요)
$histFile = Join-Path $Data 'data-history.json'         # 수정 이력 (되돌리기용)
$AdminIds = @('admin')                                  # 관리자 아이디. 일반 가입으로는 이 아이디를 만들 수 없어요
function New-D { return @{} }
function Arr($x) { $l = New-Object 'System.Collections.Generic.List[object]'; if ($x) { foreach ($y in $x) { $l.Add($y) } }; return ,$l.ToArray() }   # 빈 목록도 안전하게 보내요
function Is-Admin($id) { if (-not $id) { return $false }; $uu = Load-Json $usersFile; return ($uu.ContainsKey($id) -and [string]$uu[$id]['role'] -eq '관리자') }   # 가입자 정보의 role(일반/관리자)로 구분해요
function Add-Log([string]$who, [string]$what) {
  $l = New-Object 'System.Collections.Generic.List[object]'; $o = Load-Json $adminLog
  if ($o.ContainsKey('log')) { foreach ($x in $o['log']) { $l.Add($x) } }
  $e = New-D; $e['t'] = (Get-Date).ToString('s'); $e['admin'] = $who; $e['what'] = $what; $l.Add($e)
  while ($l.Count -gt 1000) { $l.RemoveAt(0) }
  $o['log'] = $l.ToArray(); Save-Json $adminLog $o
}
# 관리자 계정이 없으면 한 번 만들고, 첫 비밀번호는 server-data/admin-first-password.txt 에만 적어요 (GitHub에 안 올라가요)
$u0 = Load-Json $usersFile
if (-not $u0.ContainsKey('admin')) {
  $rb = New-Object byte[] 9; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($rb); $apw = ([Convert]::ToBase64String($rb)) -replace '[+/=]', 'x'
  $salt = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($salt)
  $r = New-D; $r['salt'] = [Convert]::ToBase64String($salt); $r['hash'] = (New-Hash $apw $salt $AuthIter); $r['iter'] = $AuthIter; $r['algo'] = 'PBKDF2-SHA256'; $r['created'] = (Get-Date).ToString('s'); $r['role'] = '관리자'
  $u0['admin'] = $r; Save-Json $usersFile $u0
  [IO.File]::WriteAllText((Join-Path $Data 'admin-first-password.txt'), "관리자 아이디: admin`n첫 비밀번호: $apw`n(로그인한 뒤 이 파일은 지워도 돼요)`n", $utf8)
  Write-Host "관리자 계정을 만들었어요. 첫 비밀번호는 $Data\admin-first-password.txt 에 있어요"
}
$u0 = Load-Json $usersFile; $mig = $false          # 예전 가입자에게 role 이 없으면 채워 줘요 (admin 만 관리자)
foreach ($k in @($u0.Keys)) { if (-not $u0[$k].ContainsKey('role')) { $u0[$k]['role'] = $(if ($k -eq 'admin') { '관리자' } else { '일반' }); $mig = $true } }
if ($mig) { Save-Json $usersFile $u0 }
# 서비스 데이터: 원본 json + 수정값. 관리자가 고칠 수 있는 칸만 허용해요
$EditFields = @{ 'oreums.json' = @('왕복_분','정상까지_분','난이도','추천계절','비오는날_가능','한줄소개','확인필요'); 'places.json' = @('주차','머무는_분','아이_등급','비오는날_포인트') }
$ListKey = @{ 'oreums.json' = '오름'; 'places.json' = '장소' }
function Merged-Data([string]$file) {      # 원본 + 관리자가 추가한 것 − 관리자가 삭제한 것, 그 위에 고친 값 덧씌우기
  $d = $json.DeserializeObject([IO.File]::ReadAllText((Join-Path $Root $file), $utf8)); $key = $ListKey[$file]
  $ov = Load-Json $overFile; $del = @(); $add = @()
  if ($ov.ContainsKey('__deleted__') -and $ov['__deleted__'].ContainsKey($file)) { $del = @($ov['__deleted__'][$file]) }
  if ($ov.ContainsKey('__added__') -and $ov['__added__'].ContainsKey($file)) { $add = @($ov['__added__'][$file]) }
  $list = New-Object 'System.Collections.Generic.List[object]'
  foreach ($i in $d[$key]) { if ($del -notcontains [string]$i['이름']) { $list.Add($i) } }
  foreach ($i in $add) { if ($del -notcontains [string]$i['이름']) { $list.Add($i) } }
  if ($ov.ContainsKey($file)) { foreach ($i in $list) { $n = [string]$i['이름']; if ($ov[$file].ContainsKey($n)) { foreach ($k in @($ov[$file][$n].Keys)) { $i[$k] = $ov[$file][$n][$k] } } } }
  $d[$key] = $list.ToArray(); return $d
}
while ($l.IsListening) {
  $c = $l.GetContext()
  try {
    $path = $c.Request.Url.AbsolutePath
    if ($c.Request.HttpMethod -eq 'POST' -and $path -eq '/recommend') {
      $body = (New-Object IO.StreamReader($c.Request.InputStream, $utf8)).ReadToEnd()
      $id = [guid]::NewGuid().ToString('N').Substring(0, 8)
      $tmp = Join-Path $Queue "req-$id.tmp"; $req = Join-Path $Queue "req-$id.json"; $res = Join-Path $Queue "res-$id.json"
      [IO.File]::WriteAllText($tmp, $body, $utf8); Move-Item $tmp $req
      Write-Host "[$(Get-Date -Format HH:mm:ss)] 요청 받음 $id — 하위 에이전트 답을 기다리는 중"
      $deadline = (Get-Date).AddSeconds($WaitSec)
      while (-not (Test-Path $res) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
      if (Test-Path $res) {
        Start-Sleep -Milliseconds 400
        Send $c 200 'application/json; charset=utf-8' ([IO.File]::ReadAllBytes($res))
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 답 전달 $id"
      } else {
        Remove-Item $req -ErrorAction SilentlyContinue
        Send $c 504 'text/plain; charset=utf-8' ($utf8.GetBytes('에이전트가 시간 안에 답하지 못했어'))
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 시간 초과 $id"
      }
      continue
    }
    if ($c.Request.HttpMethod -eq 'POST' -and $path -eq '/chat') {
      $body = (New-Object IO.StreamReader($c.Request.InputStream, $utf8)).ReadToEnd()
      $id = [guid]::NewGuid().ToString('N').Substring(0, 8)
      $tmp = Join-Path $Queue "chat-req-$id.tmp"; $req = Join-Path $Queue "chat-req-$id.json"; $res = Join-Path $Queue "chat-res-$id.txt"
      [IO.File]::WriteAllText($tmp, $body, $utf8); Move-Item $tmp $req
      Write-Host "[$(Get-Date -Format HH:mm:ss)] 챗봇 질문 받음 $id — 하위 에이전트 답을 기다리는 중"
      $deadline = (Get-Date).AddSeconds($WaitSec)
      while (-not (Test-Path $res) -and (Get-Date) -lt $deadline) { Start-Sleep -Milliseconds 500 }
      if (Test-Path $res) {
        Start-Sleep -Milliseconds 300
        Send $c 200 'text/plain; charset=utf-8' ([IO.File]::ReadAllBytes($res))
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 챗봇 답 전달 $id"
      } else {
        Remove-Item $req -ErrorAction SilentlyContinue
        Send $c 504 'text/plain; charset=utf-8' ($utf8.GetBytes('에이전트가 시간 안에 답하지 못했어'))
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 챗봇 시간 초과 $id"
      }
      continue
    }
    if ($path -eq '/feedback') {
      $agg = Load-Feedback
      if ($c.Request.HttpMethod -eq 'POST') {
        $body = (New-Object IO.StreamReader($c.Request.InputStream, $utf8)).ReadToEnd()
        $b = $json.DeserializeObject($body); $name = [string]$b['오름']
        if ($name.Length -gt 0 -and $name.Length -le 40) {
          Add-Vote $agg $name $b['지난의견'] -1
          Add-Vote $agg $name $b['새의견'] 1
          [IO.File]::WriteAllText($fbFile, $json.Serialize($agg), $utf8)
          Write-Host "[$(Get-Date -Format HH:mm:ss)] 의견 받음: $name"
        }
      }
      Send $c 200 'application/json; charset=utf-8' ($utf8.GetBytes($json.Serialize($agg))); continue
    }
    if ($path -like '/recs*' -or $path -like '/admin/*') {
      $me = Auth-User $c; $now = Get-Date
      if (-not $me) { Send-Json $c 401 @{ 오류 = '로그인이 필요해' }; continue }
      if ($path -like '/recs*') {                                       # ── 내 추천 기록 (내 아이디 것만) ──
        $all = Load-Json $recsFile; $mine = New-Object 'System.Collections.Generic.List[object]'
        if ($all.ContainsKey($me)) { foreach ($x in $all[$me]) { $mine.Add($x) } }
        if ($c.Request.HttpMethod -eq 'GET') { Send-Json $c 200 @{ 기록 = $mine.ToArray() }; continue }
        $b = Read-Body $c
        if ($path -eq '/recs' -and $b) {
          $cond = $b['조건']; $recs = $b['추천']
          if (-not $cond -or -not ($recs -is [System.Collections.IEnumerable])) { Send-Json $c 400 @{ 오류 = '기록 형식이 맞지 않아' }; continue }
          $e = New-D; $e['id'] = 'r_' + $now.ToString('yyyyMMddHHmmss') + '_' + ([guid]::NewGuid().ToString('N').Substring(0, 4)); $e['일시'] = $now.ToString('s')
          $cd = New-D; foreach ($k in @('이동수단','가능한_시간','동행','날씨')) { $v = [string]$cond[$k]; if ($v) { $cd[$k] = $v.Substring(0, [math]::Min(20, $v.Length)) } }; $e['조건'] = $cd
          $m = [string]$b['방식']; if ($m -ne 'AI') { $m = '규칙' }; $e['방식'] = $m
          $rl = New-Object 'System.Collections.Generic.List[object]'
          foreach ($r in $recs) { if ($rl.Count -ge 6) { break }; $x = New-D; $x['순서'] = [int]$r['순서']; $x['오름'] = ([string]$r['오름']).Substring(0, [math]::Min(30, ([string]$r['오름']).Length)); $x['이유'] = ([string]$r['이유']).Substring(0, [math]::Min(150, ([string]$r['이유']).Length)); $rl.Add($x) }
          $e['추천'] = $rl.ToArray(); $e['결과'] = $(if ($rl.Count -gt 0) { '코스' } else { '없음' })
          $nl = New-Object 'System.Collections.Generic.List[object]'; if ($b['안내'] -is [System.Collections.IEnumerable]) { foreach ($s in $b['안내']) { if ($nl.Count -ge 3) { break }; $s = [string]$s; $nl.Add($s.Substring(0, [math]::Min(160, $s.Length))) } }; $e['안내'] = $nl.ToArray()
          $mine.Add($e); while ($mine.Count -gt 100) { $mine.RemoveAt(0) }
          $all[$me] = $mine.ToArray(); Save-Json $recsFile $all; Send-Json $c 200 @{ id = $e['id'] }; continue
        }
        if ($path -eq '/recs/delete' -and $b) { $id = [string]$b['id']; $keep = New-Object 'System.Collections.Generic.List[object]'; foreach ($x in $mine) { if ([string]$x['id'] -ne $id) { $keep.Add($x) } }; $all[$me] = $keep.ToArray(); Save-Json $recsFile $all; Send-Json $c 200 @{ 성공 = $true }; continue }
        if ($path -eq '/recs/clear') { $all.Remove($me); Save-Json $recsFile $all; Send-Json $c 200 @{ 성공 = $true }; continue }
        Send-Json $c 404 @{ 오류 = '없는 주소야' }; continue
      }
      if (-not (Is-Admin $me)) { Send-Json $c 403 @{ 오류 = '관리자만 쓸 수 있어' }; continue }   # ── 여기부터 관리자 (서버가 매번 확인) ──
      $users = Load-Json $usersFile
      if ($path -eq '/admin/members') {
        $rows = New-Object 'System.Collections.Generic.List[object]'
        foreach ($k in $users.Keys) { $r = New-D; $r['id'] = $k; $r['가입'] = [string]$users[$k]['created']; $r['최근로그인'] = [string]$users[$k]['last']; $f = $Fails[$k]; $r['잠김'] = [bool]($f -and $f.n -ge 5 -and $now -lt $f.until); $r['관리자'] = ([string]$users[$k]['role'] -eq '관리자'); $r['역할'] = [string]$users[$k]['role']; $rows.Add($r) }   # 해시·소금은 절대 안 보내요
        Send-Json $c 200 @{ 회원 = $rows.ToArray() }; continue
      }
      if ($path -eq '/admin/unlock') { $b = Read-Body $c; $id = [string]$b['id']; $Fails.Remove($id); Add-Log $me "잠금 풀기: $id"; Send-Json $c 200 @{ 성공 = $true }; continue }
      if ($path -eq '/admin/delete-member') {
        $b = Read-Body $c; $id = [string]$b['id']
        if (Is-Admin $id) { Send-Json $c 400 @{ 오류 = '관리자 계정은 지울 수 없어' }; continue }
        if (-not $users.ContainsKey($id)) { Send-Json $c 404 @{ 오류 = '없는 아이디야' }; continue }
        $users.Remove($id); Save-Json $usersFile $users
        foreach ($f in @($recFile, $recsFile)) { $o = Load-Json $f; if ($o.ContainsKey($id)) { $o.Remove($id); Save-Json $f $o } }
        foreach ($t in @($Sessions.Keys)) { if ($Sessions[$t].id -eq $id) { $Sessions.Remove($t) } }
        Add-Log $me "회원 삭제(기록 포함): $id"; Send-Json $c 200 @{ 성공 = $true }; continue
      }
      if ($path -eq '/admin/stats') {                                   # 합계만. 한 사람의 질문·추천 내용은 안 보내요
        $rec = Load-Json $recFile; $rcs = Load-Json $recsFile
        $cnt = @{ chat = 0; plan = 0; up = 0; down = 0 }
        foreach ($k in $rec.Keys) { foreach ($x in $rec[$k]) { $t = [string]$x['type']; if ($t -eq 'chat') { $cnt.chat++ } elseif ($t -eq 'plan') { $cnt.plan++ } elseif ($t -eq 'vote') { if (([string]$x['text']).EndsWith('좋아요')) { $cnt.up++ } elseif (([string]$x['text']).EndsWith('별로예요')) { $cnt.down++ } } } }
        $how = @{}; $tm = @{}; $wh = @{}; $top = @{}; $none = 0; $ai = 0; $total = 0
        foreach ($k in $rcs.Keys) { foreach ($x in $rcs[$k]) { $total++; $cd = $x['조건']; $how[[string]$cd['이동수단']]++; $tm[[string]$cd['가능한_시간']]++; $wh[[string]$cd['동행']]++; if ($x['결과'] -eq '없음') { $none++ }; if ($x['방식'] -eq 'AI') { $ai++ }; foreach ($r in $x['추천']) { $top[[string]$r['오름']]++ } } }
        $newToday = 0; $newWeek = 0; foreach ($k in $users.Keys) { if (Is-Admin $k) { continue }; $cr = [datetime]::Parse([string]$users[$k]['created']); if ($cr.Date -eq $now.Date) { $newToday++ }; if ($cr -gt $now.AddDays(-7)) { $newWeek++ } }
        $names = @(); foreach ($f in @('oreums.json','places.json')) { foreach ($i in (Merged-Data $f)[$ListKey[$f]]) { $names += [string]$i['이름'] } }
        $asked = @{}; foreach ($k in $rec.Keys) { foreach ($x in $rec[$k]) { if ($x['type'] -eq 'chat') { $q = ([string]$x['text']) -replace '\s', ''; foreach ($n in $names) { $key = ($n -split '[·( ]')[0]; if ($key.Length -ge 2 -and $q.Contains($key)) { $asked[$n]++ } } } } }
        function Top($h) { $o = @(); foreach ($e in ($h.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 5)) { $d = New-D; $d['이름'] = $e.Key; $d['횟수'] = $e.Value; $o += $d }; return ,$o }
        $memberCount = 0; foreach ($k in $users.Keys) { if (-not (Is-Admin $k)) { $memberCount++ } }
        Send-Json $c 200 @{ 회원수 = $memberCount; 오늘가입 = $newToday; 이번주가입 = $newWeek; 몽이질문 = $cnt.chat; 일정담기 = $cnt.plan; 좋아요 = $cnt.up; 별로예요 = $cnt.down; 추천횟수 = $total; 추천없음 = $none; AI추천 = $ai; 이동수단 = (Top $how); 시간 = (Top $tm); 동행 = (Top $wh); 많이추천된오름 = (Top $top); 많이물어본곳 = (Top $asked) }; continue
      }
      if ($path -eq '/admin/data' -and $c.Request.HttpMethod -eq 'GET') {
        $o = @{}; foreach ($f in $EditFields.Keys) { $o[$f] = (Merged-Data $f)[$ListKey[$f]] }
        $hh = Load-Json $histFile; $ov0 = Load-Json $overFile; $dl0 = @{}
        foreach ($f in $EditFields.Keys) { $tl = New-Object 'System.Collections.Generic.List[object]'; if ($ov0.ContainsKey('__deleted__') -and $ov0['__deleted__'].ContainsKey($f)) { foreach ($x in $ov0['__deleted__'][$f]) { $tl.Add($x) } }; $dl0[$f] = $tl.ToArray() }
        Send-Json $c 200 @{ 삭제됨 = $dl0; 편집칸 = $EditFields; 데이터 = $o; 이력 = (Arr $(if ($hh.ContainsKey('h')) { $hh['h'] })) }; continue
      }
      if ($path -eq '/admin/data/update' -or $path -eq '/admin/data/revert') {
        $b = Read-Body $c; $ov = Load-Json $overFile; $hh = Load-Json $histFile
        $hl = New-Object 'System.Collections.Generic.List[object]'; if ($hh.ContainsKey('h')) { foreach ($x in $hh['h']) { $hl.Add($x) } }
        if ($path -eq '/admin/data/update') {
          $f = [string]$b['file']; $n = [string]$b['이름']; $field = [string]$b['field']; $val = $b['value']
          if (-not $EditFields.ContainsKey($f) -or ($EditFields[$f] -notcontains $field)) { Send-Json $c 400 @{ 오류 = '고칠 수 없는 칸이야' }; continue }
          $cur = $null; foreach ($i in (Merged-Data $f)[$ListKey[$f]]) { if ([string]$i['이름'] -eq $n) { $cur = $i } }
          if (-not $cur) { Send-Json $c 404 @{ 오류 = '없는 항목이야' }; continue }
          if ($field -eq '난이도' -and $val -notin @('쉬움','보통','어려움')) { Send-Json $c 400 @{ 오류 = '난이도는 쉬움·보통·어려움 중에서 골라 줘' }; continue }
          if ($field -eq '비오는날_가능' -and $val -notin @('가능','조건부','불가')) { Send-Json $c 400 @{ 오류 = '가능·조건부·불가 중에서 골라 줘' }; continue }
          if ($field -eq '확인필요') { $vl = New-Object 'System.Collections.Generic.List[object]'; foreach ($pp in @($val)) { if ($vl.Count -lt 20) { $vl.Add([string]$pp) } }; $val = $vl.ToArray() } elseif ($val -is [string]) { $val = $val.Substring(0, [math]::Min(300, $val.Length)) }
          $h = New-D; $h['t'] = $now.ToString('s'); $h['admin'] = $me; $h['file'] = $f; $h['이름'] = $n; $h['field'] = $field; $h['old'] = $cur[$field]; $h['new'] = $val; $hl.Add($h)
          Add-Log $me "데이터 수정: $f / $n / $field"
        } else {
          $ix = [int]$b['index']; if ($ix -lt 0 -or $ix -ge $hl.Count) { Send-Json $c 404 @{ 오류 = '없는 이력이야' }; continue }
          $src = $hl[$ix]; $f = [string]$src['file']; $n = [string]$src['이름']; $field = [string]$src['field']; $val = $src['old']
          $cur = $null; foreach ($i in (Merged-Data $f)[$ListKey[$f]]) { if ([string]$i['이름'] -eq $n) { $cur = $i } }
          $h = New-D; $h['t'] = $now.ToString('s'); $h['admin'] = $me; $h['file'] = $f; $h['이름'] = $n; $h['field'] = $field; $h['old'] = $cur[$field]; $h['new'] = $val; $h['되돌림'] = $true; $hl.Add($h)
          Add-Log $me "데이터 되돌리기: $f / $n / $field"
        }
        if (-not $ov.ContainsKey($f)) { $ov[$f] = New-D }; if (-not $ov[$f].ContainsKey($n)) { $ov[$f][$n] = New-D }; $ov[$f][$n][$field] = $val
        while ($hl.Count -gt 300) { $hl.RemoveAt(0) }
        $hh['h'] = $hl.ToArray(); Save-Json $histFile $hh; Save-Json $overFile $ov
        Send-Json $c 200 @{ 성공 = $true }; continue
      }
      if ($path -eq '/admin/member') {                                   # 회원 한 명의 이용 기록 (비밀번호·해시는 없음). 열람은 관리자 기록에 남아요
        $id = [string]$c.Request.QueryString['id']
        if (-not $users.ContainsKey($id)) { Send-Json $c 404 @{ 오류 = '없는 아이디야' }; continue }
        $rec = Load-Json $recFile; $rcs = Load-Json $recsFile
        Add-Log $me "회원 이용 기록 열람: $id"
        Send-Json $c 200 @{ id = $id; 역할 = [string]$users[$id]['role']; 가입 = [string]$users[$id]['created']; 최근로그인 = [string]$users[$id]['last']; 활동 = (Arr $(if ($rec.ContainsKey($id)) { $rec[$id] })); 추천 = (Arr $(if ($rcs.ContainsKey($id)) { $rcs[$id] })) }; continue
      }
      if ($path -eq '/admin/data/add' -or $path -eq '/admin/data/delete' -or $path -eq '/admin/data/restore') {
        $b = Read-Body $c; $f = [string]$b['file']; $ov = Load-Json $overFile
        if (-not $ListKey.ContainsKey($f)) { Send-Json $c 400 @{ 오류 = '없는 자료야' }; continue }
        foreach ($k in @('__added__','__deleted__')) { if (-not $ov.ContainsKey($k)) { $ov[$k] = New-D } }
        $cur = @{}; foreach ($i in (Merged-Data $f)[$ListKey[$f]]) { $cur[[string]$i['이름']] = $true }
        if ($path -eq '/admin/data/add') {
          $it = $b['item']; $n = ([string]$it['이름']).Trim()
          if ($n.Length -lt 1 -or $n.Length -gt 30) { Send-Json $c 400 @{ 오류 = '이름은 1~30자로 써 줘' }; continue }
          if ($cur.ContainsKey($n)) { Send-Json $c 409 @{ 오류 = '같은 이름이 이미 있어' }; continue }
          $new = New-D; $new['이름'] = $n
          $bad = ""
          $allow = $(if ($f -eq 'oreums.json') { @('지역','위치','정상까지_분','왕복_분','난이도','추천계절','비오는날_가능','한줄소개','어울리는_동행','분위기') } else { @('종류','위치','주소','주차','머무는_분','아이_등급','비오는날_포인트') })
          foreach ($k in $allow) {
            $v = $it[$k]; if ($null -eq $v -or ([string]$v).Trim() -eq '') { continue }
            if ($k -in @('어울리는_동행','분위기')) { $ll = New-Object 'System.Collections.Generic.List[object]'; foreach ($pp in ([string]$v -split '[,，、]')) { $tt = $pp.Trim(); if ($tt -and $ll.Count -lt 8) { $ll.Add($tt) } }; $new[$k] = $ll.ToArray() }
            elseif ($k -in @('정상까지_분','머무는_분')) { $num = 0; if ([int]::TryParse([string]$v, [ref]$num)) { $new[$k] = $num } else { $bad = "$k 는 숫자로 써 줘" } }
            else { $s = ([string]$v).Trim(); $new[$k] = $s.Substring(0, [math]::Min(300, $s.Length)) }
          }
          if ($bad) { Send-Json $c 400 @{ 오류 = $bad }; continue }
          if ($new.ContainsKey('난이도') -and $new['난이도'] -notin @('쉬움','보통','어려움')) { Send-Json $c 400 @{ 오류 = '난이도는 쉬움·보통·어려움 중에서 골라 줘' }; continue }
          if ($new.ContainsKey('비오는날_가능') -and $new['비오는날_가능'] -notin @('가능','조건부','불가')) { Send-Json $c 400 @{ 오류 = '비 오는 날은 가능·조건부·불가 중에서 골라 줘' }; continue }
          if ($f -eq 'oreums.json') { $new['확인필요'] = @('관리자가 직접 추가한 항목이라 값이 아직 확인되지 않았어'); $new['자료상태'] = '관리자 추가' }
          $al = New-Object 'System.Collections.Generic.List[object]'; if ($ov['__added__'].ContainsKey($f)) { foreach ($x in $ov['__added__'][$f]) { $al.Add($x) } }
          $al.Add($new); $ov['__added__'][$f] = $al.ToArray(); Save-Json $overFile $ov; Add-Log $me "데이터 추가: $f / $n"
        } else {
          $n = [string]$b['이름']
          $dl = New-Object 'System.Collections.Generic.List[object]'; if ($ov['__deleted__'].ContainsKey($f)) { foreach ($x in $ov['__deleted__'][$f]) { $dl.Add($x) } }
          if ($path -eq '/admin/data/delete') {
            if (-not $cur.ContainsKey($n)) { Send-Json $c 404 @{ 오류 = '없는 항목이야' }; continue }
            $dl.Add($n); Add-Log $me "데이터 삭제: $f / $n"
          } else { $keep = New-Object 'System.Collections.Generic.List[object]'; foreach ($x in $dl) { if ([string]$x -ne $n) { $keep.Add($x) } }; $dl = $keep; Add-Log $me "데이터 복원: $f / $n" }
          $ov['__deleted__'][$f] = $dl.ToArray(); Save-Json $overFile $ov
        }
        Send-Json $c 200 @{ 성공 = $true }; continue
      }
      if ($path -eq '/admin/log') { $o = Load-Json $adminLog; Send-Json $c 200 @{ 로그 = (Arr $(if ($o.ContainsKey('log')) { $o['log'] })) }; continue }
      Send-Json $c 404 @{ 오류 = '없는 주소야' }; continue
    }
    if ($path -like '/auth/*' -or $path -like '/records*') {
      $now = Get-Date
      if ($path -eq '/auth/signup' -and $c.Request.HttpMethod -eq 'POST') {
        $b = Read-Body $c; $id = ([string]$b['id']).Trim().ToLower(); $pw = [string]$b['pw']
        if ($AdminIds -contains $id) { Send-Json $c 400 @{ 오류 = '쓸 수 없는 아이디야' }; continue }
        if ($id -notmatch '^[a-z0-9_]{4,20}$') { Send-Json $c 400 @{ 오류 = '아이디는 영어 소문자·숫자·밑줄(_) 4~20자로 만들어 줘' }; continue }
        if ($pw.Length -lt 8 -or $pw.Length -gt 64) { Send-Json $c 400 @{ 오류 = '비밀번호는 8~64자로 만들어 줘' }; continue }
        $u = Load-Json $usersFile
        if ($u.ContainsKey($id)) { Send-Json $c 409 @{ 오류 = '이미 있는 아이디야. 다른 걸로 해 줘' }; continue }
        $salt = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($salt)
        $u[$id] = @{ role = '일반'; salt = [Convert]::ToBase64String($salt); hash = (New-Hash $pw $salt $AuthIter); iter = $AuthIter; algo = 'PBKDF2-SHA256'; created = $now.ToString('s') }
        Save-Json $usersFile $u
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 가입: $id"
        Send-Json $c 200 @{ 성공 = $true }; continue
      }
      if ($path -eq '/auth/login' -and $c.Request.HttpMethod -eq 'POST') {
        $b = Read-Body $c; $id = ([string]$b['id']).Trim().ToLower(); $pw = [string]$b['pw']
        $f = $Fails[$id]
        if ($f -and $f.n -ge 5 -and $now -lt $f.until) { Send-Json $c 429 @{ 오류 = '비밀번호를 여러 번 틀렸어. 1분 뒤에 다시 해 줘' }; continue }
        $u = Load-Json $usersFile; $ok = $false
        if ($u.ContainsKey($id)) { $r = $u[$id]; $salt = [Convert]::FromBase64String([string]$r['salt']); $ok = Same-Text (New-Hash $pw $salt ([int]$r['iter'])) ([string]$r['hash']) }
        else { [void](New-Hash $pw (New-Object byte[] 16) $AuthIter) }      # 없는 아이디도 같은 시간이 걸리게
        if (-not $ok) {
          $n = 1; if ($f -and $now -lt $f.until) { $n = $f.n + 1 }; $Fails[$id] = @{ n = $n; until = $now.AddMinutes(1) }
          Send-Json $c 401 @{ 오류 = '아이디나 비밀번호가 맞지 않아' }; continue
        }
        $Fails.Remove($id); $u[$id]['last'] = $now.ToString('s'); Save-Json $usersFile $u
        $tk = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($tk); $tok = ([BitConverter]::ToString($tk) -replace '-', '').ToLower()
        $Sessions[$tok] = @{ id = $id; until = $now.AddHours(8) }
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 로그인: $id"
        Send-Json $c 200 @{ id = $id; token = $tok; admin = (Is-Admin $id) }; continue
      }
      $me = Auth-User $c
      if ($path -eq '/auth/logout' -and $c.Request.HttpMethod -eq 'POST') { $h = [string]$c.Request.Headers['Authorization']; if ($h.StartsWith('Bearer ')) { $Sessions.Remove($h.Substring(7)) }; Send-Json $c 200 @{ 성공 = $true }; continue }
      if ($path -eq '/auth/me') { if ($me) { Send-Json $c 200 @{ id = $me; admin = (Is-Admin $me) } } else { Send-Json $c 401 @{ 오류 = '로그인이 필요해' } }; continue }
      if ($path -like '/records*') {
        if (-not $me) { Send-Json $c 401 @{ 오류 = '로그인이 필요해' }; continue }
        $all = Load-Json $recFile
        if ($c.Request.HttpMethod -eq 'GET') { $mine = @(); if ($all.ContainsKey($me)) { $mine = $all[$me] }; Send-Json $c 200 @{ 기록 = $mine }; continue }
        if ($path -eq '/records/clear' -and $c.Request.HttpMethod -eq 'POST') { $all.Remove($me); Save-Json $recFile $all; Send-Json $c 200 @{ 성공 = $true }; continue }
        if ($c.Request.HttpMethod -eq 'POST') {
          $b = Read-Body $c; $type = [string]$b['type']; $text = [string]$b['text']
          if ($type -notin @('chat','plan','vote') -or $text.Length -eq 0) { Send-Json $c 400 @{ 오류 = '기록 형식이 맞지 않아' }; continue }
          if ($text.Length -gt 300) { $text = $text.Substring(0, 300) }
          $list = New-Object 'System.Collections.Generic.List[object]'; if ($all.ContainsKey($me)) { foreach ($x in $all[$me]) { $list.Add($x) } }
          $e = New-Object 'System.Collections.Generic.Dictionary[string,object]'; $e['t'] = $now.ToString('s'); $e['type'] = $type; $e['text'] = $text; $list.Add($e)
          while ($list.Count -gt 200) { $list.RemoveAt(0) }
          $all[$me] = $list.ToArray(); Save-Json $recFile $all
          Send-Json $c 200 @{ 성공 = $true }; continue
        }
      }
      Send-Json $c 404 @{ 오류 = '없는 주소야' }; continue
    }
    if ($path -eq '/config.js') { Send $c 200 $types['.js'] ($utf8.GetBytes($testConfig)); continue }
    if ($path -eq '/oreums.json' -or $path -eq '/places.json') { Send $c 200 $types['.json'] ($utf8.GetBytes($json.Serialize((Merged-Data $path.TrimStart('/'))))); continue }
    $p = [Uri]::UnescapeDataString($path.TrimStart('/')); if ($p -eq '') { $p = 'index.html' }
    $f = Join-Path $Root $p
    if ((Test-Path $f -PathType Leaf) -and ($f.StartsWith($Root))) {
      $t = $types[[IO.Path]::GetExtension($f)]; if (-not $t) { $t = 'application/octet-stream' }
      Send $c 200 $t ([IO.File]::ReadAllBytes($f))
    } else { Send $c 404 'text/plain' ($utf8.GetBytes('없어')) }
  } catch { Write-Host "오류: $_"; try { $c.Response.Abort() } catch {} }
}
