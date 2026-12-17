# 내 컴퓨터에서만 쓰는 AI 추천 테스트 서버 (인터넷으로 아무것도 보내지 않아요)
#
# 하는 일
#   1) 앱 파일(-Root)을 http://localhost:<포트>/ 로 보여 줘요.
#   2) /config.js 요청에는 저장소의 config.js 대신 "테스트용 설정"(mode: proxy, endpoint: /recommend)을 돌려줘요.
#      → 저장소의 config.js는 그대로 '연결 안 함'이에요.
#   3) 앱이 /recommend 로 보낸 요청({system, input})을 -Queue 폴더에 req-<번호>.json 으로 저장하고,
#      같은 폴더에 res-<번호>.json 이 생길 때까지 기다렸다가 그 내용을 앱에 돌려줘요.
#      res 파일은 'AI 역할을 맡은 하위 에이전트'가 써 줘요.
# 쓰는 법: powershell -NoProfile -File ai-test-server.ps1 -Root <app 폴더> -Queue <빈 폴더> [-Port 8770]
param([string]$Root, [string]$Queue, [int]$Port = 8770, [int]$WaitSec = 150)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Queue | Out-Null
$utf8 = New-Object Text.UTF8Encoding($false)
$types = @{ '.html'='text/html; charset=utf-8'; '.css'='text/css; charset=utf-8'; '.js'='text/javascript; charset=utf-8'; '.json'='application/json; charset=utf-8'; '.md'='text/plain; charset=utf-8' }
$testConfig = "window.AI_CONFIG = { mode:'proxy', endpoint:'/recommend', headers:{}, timeoutMs:" + ($WaitSec * 1000 - 5000) + ", systemPromptUrl:'prompts/system-prompt.md' };"
$l = New-Object System.Net.HttpListener
$l.Prefixes.Add("http://localhost:$Port/")
$l.Start()
Write-Host "테스트 서버 시작: http://localhost:$Port/index.html  (요청 폴더: $Queue)"
function Send($c, [int]$code, [string]$type, [byte[]]$bytes){
  $c.Response.StatusCode = $code; $c.Response.ContentType = $type
  $c.Response.OutputStream.Write($bytes, 0, $bytes.Length); $c.Response.Close()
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
    if ($path -eq '/config.js') { Send $c 200 $types['.js'] ($utf8.GetBytes($testConfig)); continue }
    $p = [Uri]::UnescapeDataString($path.TrimStart('/')); if ($p -eq '') { $p = 'index.html' }
    $f = Join-Path $Root $p
    if ((Test-Path $f -PathType Leaf) -and ($f.StartsWith($Root))) {
      $t = $types[[IO.Path]::GetExtension($f)]; if (-not $t) { $t = 'application/octet-stream' }
      Send $c 200 $t ([IO.File]::ReadAllBytes($f))
    } else { Send $c 404 'text/plain' ($utf8.GetBytes('없어')) }
  } catch { Write-Host "오류: $_"; try { $c.Response.Abort() } catch {} }
}
