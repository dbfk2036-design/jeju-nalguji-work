# 장면 + 음성 + 자막 -> pitch10.mp4 (조각을 3개씩 동시에 만들고 이어 붙여요)
import json, pathlib, subprocess, wave, numpy as np, os
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
D = pathlib.Path(__file__).parent; os.chdir(D); S = D/'seg'; S.mkdir(exist_ok=True)
FF = r'C:\Users\gram3\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe'
SR, FPS = 48000, 30
M = json.loads((D/'meta.json').read_text(encoding='utf-8')); K = list(M)
def run(*a):
    r = subprocess.run([FF, '-y', '-v', 'error', *map(str, a)], capture_output=True, text=True, encoding='utf-8', errors='replace')
    assert r.returncode == 0, r.stderr[-1500:]
def tc(t, ms):
    c = round(t*1000); h, c = divmod(c, 3600000); m, c = divmod(c, 60000); s, c = divmod(c, 1000)
    return f'{h:02}:{m:02}:{s:02},{c:03}' if ms else f'{h}:{m:02}:{s:02}.{c//10:02}'
HEAD = '''[Script Info]
ScriptType: v4.00+
PlayResX: 1920
PlayResY: 1080
WrapStyle: 0

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Malgun Gothic,48,&H00FFFFFF,&H00FFFFFF,&H30000000,&H00000000,-1,0,0,0,100,100,0,0,3,12,0,2,100,100,30,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
audio, srt, jobs, t, n = [], [], [], 0.0, 0
for i, k in enumerate(K):
    x = np.load(D/'audio'/f'{k}.npy'); dur = len(x)/SR
    lead = .5 if k.endswith('-0') else .25
    tail = 2.0 if i == len(K)-1 else (.5 if K[i+1].endswith('-0') else .3)
    fr = round((lead+dur+tail)*FPS); T = fr/FPS
    a = np.zeros(round(T*SR), np.float32); o = round(lead*SR); a[o:o+len(x)] = x; audio.append(a)
    ch = M[k]['chunks']; ev = ''
    for j, (st, s) in enumerate(ch):
        en = ch[j+1][0] if j+1 < len(ch) else dur+.15
        ev += f'Dialogue: 0,{tc(lead+st, 0)},{tc(lead+en, 0)},Default,,0,0,0,,{s}\n'
        n += 1; srt.append(f'{n}\n{tc(t+lead+st, 1)} --> {tc(t+lead+en, 1)}\n{s}\n')
    (S/f'{i:02}.ass').write_text(HEAD+ev, encoding='utf-8'); jobs.append((i, k, T, fr)); t += T
def seg(j):
    i, k, T, fr = j; prev = K[i-1] if i else k
    run('-loop', 1, '-framerate', FPS, '-t', T+1, '-i', f'img/{prev}.png', '-loop', 1, '-framerate', FPS, '-t', T+1, '-i', f'img/{k}.png', '-filter_complex',
        f"[0:v]scale=1920:1080,setsar=1,format=yuv420p[a];[1:v]scale=1920:1080,setsar=1,format=yuv420p[b];[a][b]xfade=transition=fade:duration=0.3:offset=0,ass=seg/{i:02}.ass[v]",
        '-map', '[v]', '-frames:v', fr, '-r', FPS, '-c:v', 'libx264', '-preset', 'veryfast', '-crf', 19, '-threads', 3, '-pix_fmt', 'yuv420p', f'seg/{i:02}.mp4')
with ThreadPoolExecutor(3) as ex: list(ex.map(seg, jobs))
a = np.concatenate(audio); a = a/np.abs(a).max()*.89
with wave.open('all.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((a*32767).astype('<i2').tobytes())
(D/'list.txt').write_text(''.join(f"file 'seg/{i:02}.mp4'\n" for i in range(len(K))))
run('-f', 'concat', '-safe', 0, '-i', 'list.txt', '-i', 'all.wav', '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-af', 'loudnorm=I=-16:TP=-1.5', '-ar', SR, '-ac', 2, '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart', 'pitch10.mp4')
(D/'pitch10.srt').write_text('\n'.join(srt), encoding='utf-8-sig')
# 확인: 길이와 장면 모음 (장면마다 가운데 순간)
print('계산한 길이', round(t, 2), '크기', round(os.path.getsize('pitch10.mp4')/1e6, 1), 'MB')
r = subprocess.run([FF.replace('ffmpeg.exe', 'ffprobe.exe'), '-v', 'error', '-show_entries', 'stream=codec_name,width,height,duration', '-of', 'csv=p=0', 'pitch10.mp4'], capture_output=True, text=True); print(r.stdout)
c = 0; ims = []; pts = []
for _, _, T, _ in jobs: pts.append(c+T*.6); c += T
def grab(z): run('-ss', f'{z[1]:.2f}', '-i', 'pitch10.mp4', '-frames:v', 1, '-vf', 'scale=640:-1', f'seg/c{z[0]:02}.png')
with ThreadPoolExecutor(4) as ex: list(ex.map(grab, enumerate(pts)))
for p in range(2):
    sh = Image.new('RGB', (1920, 1440))
    for q in range(min(12, len(K)-p*12)): sh.paste(Image.open(f'seg/c{p*12+q:02}.png'), (q%3*640, q//3*360))
    sh.save(f'sheet{p}.png')
