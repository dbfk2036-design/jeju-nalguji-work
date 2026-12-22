import sys, re, shutil, pathlib
root = pathlib.Path(sys.argv[1]); sub = pathlib.Path(sys.argv[2]); here = pathlib.Path(__file__).parent
deck = root/'deck'; stage = sys.argv[3]
R = lambda p: p.read_text(encoding='utf-8')
def W(p, t): p.write_text(t, encoding='utf-8', newline='\n')
if stage == 'edit':
    t = here/'pitch10.tpl.html'; x = R(t)
    for a, b in [('제주는 열흘 중 나흘 넘게 비가 옵니다', '제주는 10일 중에 4일 넘게 비가 옵니다'), ('열흘 중 나흘 넘게 비가 오는', '10일 중에 4일 넘게 비가 오는'),
                 ('그다음 취향으로 점수를 매깁니다 (최고 14점)', '비가 그치면 취향으로 점수를 매깁니다 (최고 14점)'), ('<h3>누가 했나</h3>', '<h3>제가 한 일</h3>'),
                 ('문제 정의·화면 설계·우선순위는 제가, 코드 작성은 AI 클로드와 함께', '문제 정의, 우선순위, 화면 설계. 코드는 AI 클로드와 함께 작성')]:
        assert x.count(a) == 1, a; x = x.replace(a, b)
    W(t, x)
    c = deck/'pitch10.css'; x = R(c)
    for a, b in [(' transition: opacity 350ms;', ''), (' transition: opacity 300ms, background 300ms;', '')]:
        assert x.count(a) == 1, a; x = x.replace(a, b)
    W(c, x)
    s = deck/'발표대본-10장.md'; x = R(s); rows = []; tot = 0
    body = x.split('## 그대로 읽는 대본')[1].split('## 장별 전달 팁')[0]
    for m in re.finditer(r'\*\*(\d+)장 · (.*?)\*\*\n(.*?)(?=\n\*\*\d+장 · |\Z)', body, re.S):
        b = m[3].replace('(장 넘기기)', ''); n = len(re.findall('[가-힣]', b)); two = b.count('//'); one = b.count('/') - 2*two
        sec = n/5.5 + two*1.0 + one*.5 + b.count('→')*1.0; tot += sec; rows.append(f'| {m[1]}장 {m[2]} | {round(sec)}초 |')
    assert len(rows) == 10
    f = lambda v: f'{int(v)//60}분 {round(v%60/5)*5}초'
    W(s, x.replace('{{TIME}}', f'소리 내어 읽은 시간이 아니라 글자 수로 어림한 값이에요(1초에 5.5글자, 쉬는 시간과 키 누르는 시간 포함). 꼭 시계로 한 번 재 보세요.\n\n| 장 | 약 시간 |\n|---|---|\n' + '\n'.join(rows) + f'\n| 합계 | **약 {f(tot)}** |'))
    print(f(tot), rows)
else:
    enc = '%EC%A0%9C%EC%A3%BC%EB%82%A0%EA%B6%82%EC%9D%B4'
    conv = lambda h: h.replace('jeju-nalguji-work/'+enc, 'jeju-nalguji/2026-12-17/'+enc).replace('jeju-nalguji-work', 'jeju-nalguji')
    p = root/'발표자료'/'README.md'
    W(p, '''# 날궂이 제주 · 발표자료

| 파일 | 내용 |
|---|---|
| `index.html` | **발표 슬라이드 9장.** 열고 **P 키**를 누르면 발표 모드, **← →** 로 넘기고 **Esc** 로 나가요 |
| `발표대본.md` | 9장 대본 (그대로 읽는 대본, 시간, 예상 질문) |
| `5장.html` · `발표대본-5장.md` | 시간이 짧을 때 쓰는 예비 5장과 대본 (약 2분 30초) |
| `video/pitch.mp4` · `pitch.srt` | **9장 발표 영상**과 자막 (음성 1.15배속, 약 2분 23초) |
| `video/pitch5.mp4` · `pitch5.srt` | 예비 5장 영상과 자막 (약 2분 10초) |
| `img/demo/` | 시연 화면 사진 5장 |
| `*.css` `*.js` | 슬라이드 디자인과 동작 |

- 설문 응답, 화면의 날씨·후기·제휴 카드는 가상 데이터와 예시예요.
- 마지막 장에 큐알이 두 개 있어요. 왼쪽은 아이폰용(바로 열기), 오른쪽은 안드로이드용(앱 받기)이에요.
''')
    readme = R(p)
    for base, work in [(root, True), (sub, False)]:
        f = (lambda h: h) if work else conv
        dk, out = base/'deck', base/'발표자료'
        if not work:
            for n in ['pitch10.css', 'pitch10.js', '발표대본-10장.md']: shutil.copy(deck/n, dk/n)
            W(dk/'pitch10.html', f(R(deck/'pitch10.html'))); W(out/'README.md', readme)
        W(out/'index.html', f(R(deck/'pitch10.html'))); W(out/'5장.html', f(R(deck/'pitch.html')))
        for n in ['pitch10.css', 'pitch10.js']: shutil.copy(deck/n, out/n)
        shutil.copy(deck/'발표대본-10장.md', out/'발표대본.md'); shutil.copy(deck/'발표대본.md', out/'발표대본-5장.md')
        for h in ['index.html', '5장.html']:
            for ref in re.findall(r'(?:src|href)="((?!https?:|#)[^"]+)"', R(out/h)): assert (out/ref).exists(), (out, h, ref)
        print(out, 'ok', len(list(out.rglob('*'))))
