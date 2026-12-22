# 10장 대본 음성. '|' 는 자막이 바뀌는 자리(읽을 때는 빼요)
import asyncio, edge_tts, json, pathlib, subprocess, numpy as np
D = pathlib.Path(__file__).parent; A = D/'audio'; A.mkdir(exist_ok=True)
FF = r'C:\Users\gram3\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'
SR = 48000
L = {
'1-0': '제주 여행 중에, 비가 오면 어떻게 하십니까?| 저는 서비스 기획을 하는 김, 유라입니다.| 비 오는 날 제주 여행을 살려 주는 앱,| 날궂이 제주를 소개하겠습니다.',
'2-0': '제주는 십 일 중에 사 일 넘게 비가 옵니다.',
'2-1': '일 년이면 약 백오십에서 백육십오 일입니다.',
'2-2': '비가 오면, 갈 곳을 처음부터 다시 찾아야 합니다.',
'3-0': '가장 불편한 점을 설문으로 정리했습니다.| 응답은 에이아이로 만든 가상 데이터입니다.| 일 위는 갈 곳 찾기, 사십사 퍼센트였습니다.',
'3-1': '그래서 갈 곳을 골라 주는 앱으로 정했습니다.| 첫 사용자는, 응답이 가장 많았던 친구와 연인입니다.',
'4-0': '누구랑 왔는지, 오늘 마음은 어떤지, 뭐 하고 싶은지.| 세 가지만 고르면 됩니다.',
'4-1': '고르기도 귀찮다면, 몽이에게 말하면 됩니다.',
'5-0': '제가 연인과 제주에 왔는데, 비가 온다고 해 보겠습니다.| 먼저, 연인 부부를 누릅니다.',
'5-1': '오늘은 편하게 쉬고 싶어서,| 휴식을 고릅니다.',
'5-2': '추천된 곳 중에,| 협재굴과 쌍용굴을 눌러 보겠습니다.',
'5-3': '주의할 점을 확인하고, 오늘 일정에 담습니다.',
'5-4': '구경하다 배가 고파지면, 몽이에게 배고파라고 보냅니다.| 그러면 고기국수, 흑돼지 같은 제주 음식과| 가게 이름을 알려 줍니다.',
'6-0': '추천에는 원칙이 있습니다.| 비가 오면 오름은 추천하지 않습니다.',
'6-1': '비가 그치면, 취향으로 점수를 매깁니다.',
'6-2': '그래서 비 오는 날엔 실내와 동굴을,| 그친 뒤엔 오름을 보여 줍니다.',
'7-0': '추천과 가입은 지금 돌아가고,| 에이아이 서버는 아직 연결 전입니다.',
'7-1': '기획과 화면 설계는 제가 했고,| 코드는 에이아이 클로드와 함께 작성했습니다.',
'8-0': '가장 어려웠던 점은 동선입니다.| 좋은 곳만 모으니 동쪽과 서쪽이 섞였습니다.| 그래서 지도에서 지역부터 고르게 바꿨습니다.| 추천은 갈 수 있는 순서까지라는 것을 배웠습니다.',
'8-1': '두 번째는, 실제 여행자 의견이 없었다는 점입니다.| 가상 데이터는 답이 아니라,| 물어볼 질문을 준다는 것을 배웠습니다.',
'8-2': '앞으로는 여행자들의 좋아요와 싫어요를 모아,| 쓸수록 잘 맞는 추천으로 바꾸겠습니다.',
'9-0': '비는 막는 게 아니라, 안내하는 것입니다.| 아이폰은 왼쪽, 안드로이드는 오른쪽 큐알로| 직접 써 보실 수 있습니다.| 들어 주셔서 감사합니다.',
}
SUB = [('김, 유라', '김유라'), ('십 일 중에 사 일', '10일 중에 4일'), ('백오십에서 백육십오 일', '150~165일'), ('에이아이', 'AI'), ('사십사 퍼센트', '44%'), ('연인 부부', '연인·부부'),
       ('배고파라고', '“배고파”라고'), ('갈 곳 정보를 찾기 어렵다,', '‘갈 곳 정보를 찾기 어렵다’,'), ('스무 곳', '20곳'), ('백 개', '100개'), ('다섯 명에서 열 명', '5~10명'), ('큐알', 'QR'), ('일 위는', '1위는')]
def pcm(f): return np.frombuffer(subprocess.run([FF, '-v', 'error', '-i', str(f), '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'], capture_output=True, check=True).stdout, np.float32).copy()
def rms(x, w=480): n = len(x)//w; return np.sqrt((x[:n*w].reshape(n, w)**2).mean(1))
async def one(k, t, sem):
    say = t.replace('|', ''); words = []; buf = b''
    async with sem:
        async for c in edge_tts.Communicate(say, 'ko-KR-SunHiNeural', rate='+15%', pitch='+2Hz', boundary='WordBoundary').stream():
            if c['type'] == 'audio': buf += c['data']
            elif c['type'] == 'WordBoundary': words.append([c['text'], c['offset']/1e7, c['duration']/1e7])
    (A/f'{k}.mp3').write_bytes(buf); x = pcm(A/f'{k}.mp3')
    cur = 0; pos = []
    for w, o, d in words:
        i = say.find(w, cur)
        if i >= 0: pos.append([i, o, d, w]); cur = i+len(w)
    if '김, 유라' in say:   # '김' 뒤의 쉼을 재서 0.14초로 줄여요 (이어 읽히지 않으면서 어색하지 않게)
        g = say.index('유라'); j = next(n for n, p in enumerate(pos) if p[0] >= g); lo, hi = pos[j-1][1], pos[j][1]+.15
        r = rms(x); q = r < r.max()*.02; a, b = int(lo*100), int(hi*100); best = (0, 0); s = None
        for n in range(a, b+1):
            if n < b and q[n]: s = n if s is None else s
            else:
                if s is not None and n-s > best[1]-best[0]: best = (s, n)
                s = None
        gap = (best[1]-best[0])/100; cut = max(0, gap-.14); c = int((best[0]+7)*.01*SR); x = np.concatenate([x[:c], x[c+int(cut*SR):]])
        for p in pos[j:]: p[1] -= cut
        print('이름:', [p[3] for p in pos[j-1:j+1]], f'원래 쉼 {gap:.2f}초 -> {gap-cut:.2f}초')
    r = rms(x); on = np.where(r > r.max()*.01)[0]; a = max(0, on[0]-5); b = min(len(r), on[-1]+12); x = x[a*480:b*480]
    np.save(A/f'{k}.npy', x); chunks = []; c = 0
    for part in t.split('|'):
        st = next((p[1] for p in pos if p[0] >= c), 0)-a*.01; s = part.strip()
        for u, v in SUB: s = s.replace(u, v)
        chunks.append([max(0, st), s]); c += len(part)
    chunks[0][0] = 0
    return k, dict(dur=len(x)/SR, chunks=chunks)
async def main():
    sem = asyncio.Semaphore(5); old = json.loads((D/'meta.json').read_text(encoding='utf-8')); import sys; r = {**old, **dict(await asyncio.gather(*(one(k, L[k], sem) for k in sys.argv[1:])))}
    (D/'meta.json').write_text(json.dumps({k: r[k] for k in L}, ensure_ascii=False, indent=1), encoding='utf-8')
    print('클립', len(r), '말하는 시간', round(sum(v['dur'] for v in r.values()), 1), '초 / 가장 긴 자막', max((len(c[1]), c[1]) for v in r.values() for c in v['chunks']))
asyncio.run(main())
