"""Dựng video dọc 1080×1920 từ các đoạn quay (record.py) + lớp hình (assets.swift) + nhạc + tiếng app + giọng đọc.
Chạy: python3 video/compose.py video/v01.json

Mô tả video (json):
  "clips": [{"rec": "r01", "start": 5.2, "end": 14.0}, …]   # cắt theo giây trong bản quay
  "captions": [{"title": "...", "subtitle": "...", "start": 0, "end": 3.5}]   # theo giây của video
  "end_card": 4.0
  (cũ) "source", "cut_start", "cut_end", "voice": [{"text", "at"}] — một đoạn, giọng đọc ghi tay
Tiếng hiệu ứng và câu đọc lấy từ nhật ký của bản quay (build/<rec>.json), tự đặt đúng thời điểm."""
import json, os, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, here)
import audio  # noqa: E402

spec = json.load(open(sys.argv[1]))
name = os.path.splitext(os.path.basename(sys.argv[1]))[0]
build = os.path.join(here, 'build', name); os.makedirs(build, exist_ok=True)
out = os.path.join(here, 'out', f'{name}.mp4'); os.makedirs(os.path.dirname(out), exist_ok=True)
run = lambda *a: subprocess.run(a, check=True, capture_output=True)

if 'clips' in spec:
    clips = []
    for c in spec['clips']:
        meta = json.load(open(os.path.join(here, 'build', f"{c['rec']}.json")))
        clips.append({**c, 'file': os.path.join(here, meta['video']), 'launch': meta['launch'], 'events': meta['events']})
else:
    clips = [{'file': os.path.join(here, spec['source']), 'start': spec['cut_start'], 'end': spec['cut_end'], 'events': [], 'launch': 0}]

cut = sum(c['end'] - c['start'] for c in clips)
total = cut + spec.get('end_card', 4.0)

# Tiếng: sự kiện trong nhật ký rơi vào đoạn cắt → đổi sang thời gian của video
cues, offset = [], 0.0
for c in clips:
    for e in c['events']:
        t = c['launch'] + e['t']
        if c['start'] <= t < c['end'] - 0.05:
            kind, _, value = e['e'].partition(':')
            if kind in ('sfx', 'say', 'kid'):
                cues.append((offset + t - c['start'], kind, value))
    offset += c['end'] - c['start']
cues += [(v['at'], 'say', v['text']) for v in spec.get('voice', [])]
cues += [(cut + 0.1, 'sfx', 'fanfare')] if spec.get('end_fanfare') else []

run('swift', os.path.join(here, 'assets.swift'), sys.argv[1], build)
run('python3', os.path.join(here, 'music.py'), str(total), os.path.join(build, 'music.wav'))
audio.mix(total, os.path.join(build, 'music.wav'), cues, os.path.join(here, 'build'), os.path.join(build, 'mix.wav'))

inputs = ['-loop', '1', '-t', str(total), '-i', f'{build}/bg.png']
for c in clips:
    inputs += ['-ss', str(c['start']), '-t', str(c['end'] - c['start']), '-i', c['file']]
nclip = len(clips)
mask_idx = 1 + nclip
inputs += ['-loop', '1', '-t', str(total), '-i', f'{build}/mask.png']
caps = spec['captions']
for i in range(len(caps)):
    inputs += ['-loop', '1', '-t', str(total), '-i', f'{build}/cap{i}.png']
end_idx = mask_idx + 1 + len(caps)
inputs += ['-loop', '1', '-t', str(total), '-i', f'{build}/end.png', '-i', f'{build}/mix.wav']
audio_idx = end_idx + 1

f = []
for k in range(nclip):
    f.append(f'[{1+k}:v]setpts=PTS-STARTPTS,scale=640:1391,fps=30,format=rgba[r{k}]')
f.append(''.join(f'[r{k}]' for k in range(nclip)) + f'concat=n={nclip}:v=1:a=0[ph]' if nclip > 1 else '[r0]copy[ph]')
f += [f'[{mask_idx}:v]format=gray[m]', '[ph][m]alphamerge[phm]', '[0:v][phm]overlay=220:372:eof_action=repeat[v0]']
for i, c in enumerate(caps):
    s, e = c['start'], min(c['end'], cut)
    f.append(f'[{mask_idx+1+i}:v]format=rgba,fade=in:st={s}:d=0.25:alpha=1,fade=out:st={max(s, e-0.25)}:d=0.25:alpha=1[c{i}]')
    f.append(f"[v{i}][c{i}]overlay=0:36:enable='between(t,{s},{e})'[v{i+1}]")
n = len(caps)
f.append(f'[{end_idx}:v]format=rgba,fade=in:st={cut}:d=0.45:alpha=1[ec]')
f.append(f"[v{n}][ec]overlay=0:0:enable='gte(t,{cut})',format=yuv420p[vout]")
subprocess.run(['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error', *inputs, '-filter_complex', ';'.join(f),
                '-map', '[vout]', '-map', f'{audio_idx}:a', '-t', str(total), '-r', '30', '-c:v', 'libx264', '-crf', '19',
                '-preset', 'medium', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart', out],
               check=True)
print(f'wrote {out} {total:.1f}s, {len(cues)} tiếng')
