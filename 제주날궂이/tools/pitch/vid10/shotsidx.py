import sys, json, pathlib, subprocess
from concurrent.futures import ThreadPoolExecutor
D = pathlib.Path(__file__).parent; deck = pathlib.Path(sys.argv[1]); I = D/'img'; I.mkdir(exist_ok=True)
t = (D.parent/'cap10.html').read_text(encoding='utf-8')
# 자막 자리를 위해 꼬리말을 숨기고, 넘어가는 중간 모습이 찍히지 않게 효과를 꺼요
t = t.replace("k('p');await z(30);while(cur()<", "var st=d.createElement('style');st.textContent='section::before,section::after{display:none!important}*{transition:none!important;animation:none!important}';d.head.appendChild(st);k('p');await z(30);while(cur()<")
assert 'st.textContent' in t; t = t.replace('src="pitch10.html"','src="index.html"')
cap = deck/'_capvid.html'; cap.write_text(t, encoding='utf-8')
def shot(k):
    s, n = k.split('-')
    subprocess.run([r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe', '--headless=new', '--disable-gpu', '--allow-file-access-from-files', '--hide-scrollbars', '--window-size=1920,1080',
        '--virtual-time-budget=6000', f'--user-data-dir={D/("prof"+k)}', f'--screenshot={I/(k+".png")}', f'{cap.as_uri()}?s={s}&n={n}'], capture_output=True, timeout=45)
keys = sys.argv[2:] or '1-0 2-0 2-1 2-2 3-0 3-1 4-0 4-1 5-0 5-1 5-2 5-3 5-4 6-0 7-0 7-1 7-2 8-0 8-1 9-0 9-1 9-2 9-3 10-0'.split()
try:
    with ThreadPoolExecutor(4) as ex: list(ex.map(shot, keys))
finally: cap.unlink()
import hashlib
h = {k: hashlib.md5((I/(k+'.png')).read_bytes()).hexdigest() for k in keys}; print('장면', len(h), '서로 다른 장면', len(set(h.values())))
