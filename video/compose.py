"""Ghép video dọc 1080×1920 từ bản quay màn hình + lớp hình (assets.swift) + nhạc + giọng đọc.
Chạy: python3 video/compose.py video/v06.json"""
import json, os, subprocess, sys

spec = json.load(open(sys.argv[1]))
here = os.path.dirname(os.path.abspath(__file__))
name = os.path.splitext(os.path.basename(sys.argv[1]))[0]
build = os.path.join(here, 'build', name); os.makedirs(build, exist_ok=True)
out = os.path.join(here, 'out', f'{name}.mp4'); os.makedirs(os.path.dirname(out), exist_ok=True)
run = lambda *a: subprocess.run(a, check=True, capture_output=True)

cut = spec['cut_end'] - spec['cut_start']
total = cut + spec.get('end_card', 3.0)
run('swift', os.path.join(here, 'assets.swift'), sys.argv[1], build)
run('python3', os.path.join(here, 'music.py'), str(total), os.path.join(build, 'music.wav'))
for k, v in enumerate(spec.get('voice', [])):
    run('say', '-v', 'Linh', '-r', '175', '-o', os.path.join(build, f'voice{k}.aiff'), v['text'])

inputs = ['-loop', '1', '-t', str(total), '-i', f'{build}/bg.png',
          '-ss', str(spec['cut_start']), '-t', str(cut), '-i', os.path.join(here, spec['source']),
          '-loop', '1', '-t', str(total), '-i', f'{build}/mask.png']
caps = spec['captions']
for i in range(len(caps)):
    inputs += ['-loop', '1', '-t', str(total), '-i', f'{build}/cap{i}.png']
inputs += ['-loop', '1', '-t', str(total), '-i', f'{build}/end.png']
inputs += ['-i', f'{build}/music.wav']
for k in range(len(spec.get('voice', []))):
    inputs += ['-i', f'{build}/voice{k}.aiff']

end_idx = 3 + len(caps); mus_idx = end_idx + 1
f = ['[1:v]scale=640:1391,format=rgba[ph]', '[2:v]format=gray[m]', '[ph][m]alphamerge[phm]',
     '[0:v][phm]overlay=220:372:eof_action=repeat[v0]']
for i, c in enumerate(caps):
    s, e = c['start'], min(c['end'], cut)
    f.append(f'[{3+i}:v]format=rgba,fade=in:st={s}:d=0.25:alpha=1,fade=out:st={max(s, e-0.25)}:d=0.25:alpha=1[c{i}]')
    f.append(f"[v{i}][c{i}]overlay=0:36:enable='between(t,{s},{e})'[v{i+1}]")
n = len(caps)
f.append(f'[{end_idx}:v]format=rgba,fade=in:st={cut}:d=0.45:alpha=1[ec]')
f.append(f"[v{n}][ec]overlay=0:0:enable='gte(t,{cut})',format=yuv420p[vout]")
mix = [f'[{mus_idx}:a]volume=0.35,afade=out:st={total-1.2}:d=1.2[mus]']
labels = ['[mus]']
for k, v in enumerate(spec.get('voice', [])):
    ms = int(v['at'] * 1000)
    mix.append(f'[{mus_idx+1+k}:a]adelay={ms}|{ms},volume=1.8[vo{k}]'); labels.append(f'[vo{k}]')
mix.append(''.join(labels) + f'amix=inputs={len(labels)}:normalize=0:duration=first[aout]')
cmd = ['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error', *inputs, '-filter_complex', ';'.join(f + mix),
       '-map', '[vout]', '-map', '[aout]', '-t', str(total), '-r', '30', '-c:v', 'libx264', '-crf', '19',
       '-preset', 'medium', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart', out]
subprocess.run(cmd, check=True)
print('wrote', out, f'{total:.1f}s')
