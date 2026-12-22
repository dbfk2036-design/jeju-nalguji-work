import re, json, sys, pathlib
root = pathlib.Path(sys.argv[1]); here = pathlib.Path(__file__).parent
old = (root/'deck/pitch.html').read_text(encoding='utf-8')
rain = re.search(r'<svg class="rain.*?</svg>', old, re.S).group(0)
mongi = re.sub(r'style="[^"]*"', '', re.search(r'<svg viewBox="0 0 96 82".*?</svg>', old, re.S).group(0), count=1)
qr = re.search(r'<svg viewBox="0 0 33 33".*?</svg>', old, re.S).group(0)
def mk(u):
    import qrcode
    q = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_M, border=1); q.add_data(u); q.make(fit=True); M = q.get_matrix(); n = len(M)
    return f'<svg viewBox="0 0 {n} {n}" shape-rendering="crispEdges" role="img" aria-label="큐알: {u}"><path fill="#1C2226" d="' + ''.join(f'M{x} {y}h1v1h-1z' for y in range(n) for x in range(n) if M[y][x]) + '"/></svg>'
app = re.search(r'href="(https://[^"]+/app/index.html)"', old).group(1)
drop = '<svg viewBox="0 0 24 24"><path d="M12 2.5C8.5 8 5.5 11.3 5.5 15a6.5 6.5 0 0 0 13 0c0-3.700-3-7-6.500-12.500z" fill="%s"/></svg>'
sun = '<svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="5.500" fill="#E8A05C"/></svg>'
days = ''.join(f'<div class="day wet">{drop % "#C4EBE2"}</div>' for _ in range(4)) + f'<div class="day part">{sun}</div>' + ''.join(f'<div class="day">{sun}</div>' for _ in range(5))
o = json.loads((root/'app/oreums.json').read_text(encoding='utf-8'))['오름']
from collections import Counter
print(Counter(x['비오는날_가능'][:3] for x in o))
dots = '<i></i>'*16 + '<i class="c"></i>'*4
t = (here/'pitch10.tpl.html').read_text(encoding='utf-8')
for k, v in dict(RAIN=rain, MONGI=mongi, QRWEB=mk('https://jeju-nalguji.vercel.app/'), QRAPK=mk('https://jeju-nalguji.vercel.app/apk'), APP=app, DAYS=days, DOTS=dots, SHORT='dbfk2036-design.github.io/jeju-nalguji-work').items():
    t = t.replace('{{%s}}' % k, v)
assert '{{' not in t
(root/'deck/pitch10.html').write_text(t, encoding='utf-8', newline='\n')
print(len(t))
