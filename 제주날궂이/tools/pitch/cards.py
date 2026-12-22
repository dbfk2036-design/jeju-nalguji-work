# 발표대본.md -> 발표자료/script.html (휴대폰용 대본). 대본을 고치면 pub10.py 뒤에 다시 돌려요
import sys, re, html, pathlib
roots = [pathlib.Path(a) for a in sys.argv[1:]]
x = (roots[0]/'발표자료/발표대본.md').read_bytes().decode('utf-8').replace('\r\n', '\n')
body = x.split('## 그대로 읽는 대본')[1].split('## 장별 전달 팁')[0]
sec = {int(a): int(b) for a, b in re.findall(r'^\| (\d+)장 [^|]*\| (\d+)초 \|', x, re.M)}
def fmt(s):
    s = html.escape(s.strip()); s = re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', s)
    return s
cards = []; cum = 0
for m in re.finditer(r'\*\*(\d+)장 · (.*?)\*\*\n(.*?)(?=\n\*\*\d+장 · |\Z)', body, re.S):
    n = int(m[1]); out = []
    for line in filter(None, map(str.strip, m[3].split('\n'))):
        if line.startswith('→'):
            line = line[1:].strip(); big = line.startswith('(장 넘기기)'); line = line.replace('(장 넘기기)', '').strip()
            out.append('<p class="k">→ ' + ('다음 장' if big else '한 번 누르기') + '</p>')
        # 굵은 글씨 안에 쉼표시가 있으면 나눠서 다시 굵게
        line = re.sub(r'\*\*(.+?)\*\*', lambda q: ' / '.join(f'**{p.strip()}**' for p in q[1].split(' / ')), line)
        for i, big in enumerate(line.split('//')):
            for p in big.split('/'):
                if p.strip(): out.append(f'<p>{fmt(p)}</p>')
            if i < line.count('//'): out.append('<p class="r">쉬기</p>')
    # 긴 장(5장, 8장)은 화살표 자리에서 두 화면으로 나눠요
    ks = [i for i, p in enumerate(out) if p.startswith('<p class="k">')]; L = lambda o: len(re.findall('[가-힣]', re.sub('<[^>]+>', '', ''.join(o))))
    cut = min(ks[1:], key=lambda i: abs(L(out[:i])-L(out)/2)) if n in (5, 8) else len(out)
    parts = [q for q in (out[:cut], out[cut:]) if q]
    for j, q in enumerate(parts):
        t = cum+(sec[n] if j == len(parts)-1 else round(sec[n]*L(q)/L(out))); tag = f' ({j+1}/{len(parts)})' if len(parts) > 1 else ''
        more = ' data-more' if j < len(parts)-1 else ''
        cards.append(f'<section data-t="{t}"{more}><h2><i>{n}</i>{html.escape(m[2])}{tag}</h2><div class="b">{"".join(q)}</div></section>')
    cum += sec[n]
assert len(cards) == 11
qa = re.findall(r'^\| ([^|]+\?) \| ([^|]+) \|$', x.split('## 예상 질문과 답')[1], re.M); assert len(qa) > 8
cards.append('<section class="qa"><h2>예상 질문</h2><div class="b">' + ''.join(f'<details><summary>{fmt(q)}</summary><p>{fmt(a)}</p></details>' for q, a in qa) + '</div></section>')
P = '''<!DOCTYPE html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex">
<title>발표 대본 · 날궂이 제주</title>
<style>
*{box-sizing:border-box;margin:0}
body{font-family:"Noto Sans KR","Apple SD Gothic Neo","Malgun Gothic",sans-serif;background:#1C2226;color:#FFFDF8;height:100dvh;display:flex;flex-direction:column;word-break:keep-all}
header{display:flex;align-items:center;gap:12px;padding:10px 16px;background:#2A3237}
#tm{font-size:30px;font-weight:700;font-variant-numeric:tabular-nums}
#go{flex:1;font-size:15px;line-height:1.35;color:#D9E0E3}
button{font:inherit;font-weight:700;border:0;border-radius:12px;min-height:48px;padding:0 16px;background:#46525A;color:#fff}
main{flex:1;min-height:0}
section{display:none;height:100%;overflow-y:auto;padding:14px 20px}
section.on{display:block}
h2{font-size:18px;color:#FFC48F;margin-bottom:8px}
h2 i{font-style:normal;background:#FFC48F;color:#1C2226;border-radius:8px;padding:1px 9px;margin-right:8px}
.b{font-size:28px}
.b p{line-height:1.36;margin-bottom:.3em}
b{color:#FFD23F}
.b .k{display:table;font-size:16px;font-weight:700;background:#7FE0C8;color:#1C2226;border-radius:8px;padding:3px 12px;margin:.7em 0 .35em}
.b .k:first-child{margin-top:0}
.b .r{font-size:14px;color:#B4C0C6}
.qa .b{font-size:18px}
summary{padding:12px 0;font-weight:700;border-top:1px solid #46525A}
details p{padding-bottom:12px;color:#E8ECEE}
nav{display:flex;gap:10px;padding:10px 16px calc(10px + env(safe-area-inset-bottom))}
nav button{min-height:60px;font-size:19px}
#n{flex:2;background:#FFB26B;color:#1C2226}#p{flex:1}
button:disabled{opacity:.35}
@media print{@page{margin:12mm}body{display:block;height:auto;background:#fff;color:#000}header,nav,.qa{display:none}
section{display:block;height:auto;overflow:visible;border:1px solid #999;border-radius:8px;margin-bottom:5mm;padding:5mm;break-inside:avoid}
.b{font-size:15pt!important}.b p{margin-bottom:.15em}h2{color:#000}b{color:#000;text-decoration:underline}.b .r{color:#555}h2 i,.b .k{background:#ddd;color:#000}}
</style></head><body>
<header><span id="tm">0:00</span><span id="go"></span><button id="st">시작</button></header>
<main>@@</main>
<nav><button id="p">이전</button><button id="n">다음 장 대본</button></nav>
<script>
const S=[...document.querySelectorAll('section')],$=i=>document.getElementById(i);let c=0,t0=0,el=0,run=false,lock;
const f=s=>Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0'),now=()=>el+(run?(Date.now()-t0)/1000:0);
function fit(){const s=S[c],b=s.querySelector('.b');if(s.className.includes('qa'))return;let z=32;do{b.style.fontSize=z+'px'}while(s.scrollHeight>s.clientHeight&&--z>=19)}
function tick(){const s=now(),g=+S[c].dataset.t;$('tm').textContent=f(s);$('go').textContent=g?(f(g)+'까지 여기를 마쳐요'+(run&&s>g+8?' · 조금 서둘러요':'')):'끝! 수고했어요'}
function show(i){c=Math.max(0,Math.min(S.length-1,i));S.forEach((s,j)=>s.classList.toggle('on',j===c));S[c].scrollTop=0;fit();$('p').disabled=c===0;$('n').disabled=c===S.length-1;$('n').textContent=c>=S.length-2?'예상 질문 보기':'more' in S[c].dataset?'이어서 보기':'다음 장 대본';tick()}
async function wake(){try{lock=await navigator.wakeLock.request('screen')}catch(e){}}
$('n').onclick=()=>show(c+1);$('p').onclick=()=>show(c-1);
$('st').onclick=()=>{if(run){el=now();run=false;$('st').textContent='처음으로'}else if(el){el=0;$('st').textContent='시작';show(0)}else{t0=Date.now();run=true;$('st').textContent='멈춤';wake()}tick()};
document.addEventListener('visibilitychange',()=>{if(!document.hidden&&run)wake()});
let x0=null,y0;addEventListener('touchstart',e=>{x0=e.touches[0].clientX;y0=e.touches[0].clientY},{passive:true});
addEventListener('touchend',e=>{const d=e.changedTouches[0].clientX-x0,v=e.changedTouches[0].clientY-y0;if(Math.abs(d)>70&&Math.abs(d)>2*Math.abs(v))show(c+(d<0?1:-1))},{passive:true});
addEventListener('keydown',e=>{if(e.key==='ArrowRight')show(c+1);if(e.key==='ArrowLeft')show(c-1)});
addEventListener('resize',fit);setInterval(tick,250);show(0);
</script></body></html>
'''
for r in roots:
    (r/'발표자료/script.html').write_bytes(P.replace('@@', '\n'.join(cards)).encode('utf-8'))
    p = r/'발표자료/README.md'; y = p.read_bytes().decode('utf-8'); a = '| `5장.html`'; row = '| `script.html` | **휴대폰용 대본.** 한 장씩 크게 보여 주고 시간을 재요. 인쇄하면 종이 대본이 돼요 |\n'
    if 'script.html' not in y: assert y.count(a) == 1; p.write_bytes(y.replace(a, row+a).encode('utf-8'))
print('화면', len(cards)-1, '질문', len(qa), '끝나는 시간', cum)
# 빠진 말이 없는지: 대본의 한글과 페이지의 한글 비교
H = lambda s: ''.join(re.findall('[가-힣]', s))
a = H(re.sub(r'\*\*\d+장 · .*?\*\*\n|\(장 넘기기\)', '', body)); b = H(re.sub('<[^>]+>', '', re.sub(r'<h2>.*?</h2>|<p class="[kr]">.*?</p>', '', ''.join(cards[:-1])))); print('대본과 글자가 같음', a == b, len(a))
