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
$testConfig += "window.AUTH_CONFIG = { endpoint:'/auth', recordsEndpoint:'/records' };`n"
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
    if ($path -like '/auth/*' -or $path -like '/records*') {
      $now = Get-Date
      if ($path -eq '/auth/signup' -and $c.Request.HttpMethod -eq 'POST') {
        $b = Read-Body $c; $id = ([string]$b['id']).Trim().ToLower(); $pw = [string]$b['pw']
        if ($id -notmatch '^[a-z0-9_]{4,20}$') { Send-Json $c 400 @{ 오류 = '아이디는 영어 소문자·숫자·밑줄(_) 4~20자로 만들어 줘' }; continue }
        if ($pw.Length -lt 8 -or $pw.Length -gt 64) { Send-Json $c 400 @{ 오류 = '비밀번호는 8~64자로 만들어 줘' }; continue }
        $u = Load-Json $usersFile
        if ($u.ContainsKey($id)) { Send-Json $c 409 @{ 오류 = '이미 있는 아이디야. 다른 걸로 해 줘' }; continue }
        $salt = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($salt)
        $u[$id] = @{ salt = [Convert]::ToBase64String($salt); hash = (New-Hash $pw $salt $AuthIter); iter = $AuthIter; algo = 'PBKDF2-SHA256'; created = $now.ToString('s') }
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
        $Fails.Remove($id)
        $tk = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($tk); $tok = ([BitConverter]::ToString($tk) -replace '-', '').ToLower()
        $Sessions[$tok] = @{ id = $id; until = $now.AddHours(8) }
        Write-Host "[$(Get-Date -Format HH:mm:ss)] 로그인: $id"
        Send-Json $c 200 @{ id = $id; token = $tok }; continue
      }
      $me = Auth-User $c
      if ($path -eq '/auth/logout' -and $c.Request.HttpMethod -eq 'POST') { $h = [string]$c.Request.Headers['Authorization']; if ($h.StartsWith('Bearer ')) { $Sessions.Remove($h.Substring(7)) }; Send-Json $c 200 @{ 성공 = $true }; continue }
      if ($path -eq '/auth/me') { if ($me) { Send-Json $c 200 @{ id = $me } } else { Send-Json $c 401 @{ 오류 = '로그인이 필요해' } }; continue }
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
    $p = [Uri]::UnescapeDataString($path.TrimStart('/')); if ($p -eq '') { $p = 'index.html' }
    $f = Join-Path $Root $p
    if ((Test-Path $f -PathType Leaf) -and ($f.StartsWith($Root))) {
      $t = $types[[IO.Path]::GetExtension($f)]; if (-not $t) { $t = 'application/octet-stream' }
      Send $c 200 $t ([IO.File]::ReadAllBytes($f))
    } else { Send $c 404 'text/plain' ($utf8.GetBytes('없어')) }
  } catch { Write-Host "오류: $_"; try { $c.Response.Abort() } catch {} }
}
