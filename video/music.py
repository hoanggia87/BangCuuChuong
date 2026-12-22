"""Nhạc nền vui tự tạo (không bản quyền): vòng C–G–Am–F, đàn gảy rải hợp âm + bass + nhịp nhẹ.
Chạy: python3 video/music.py <số giây> <file.wav>"""
import math, random, struct, sys, wave

seconds = float(sys.argv[1]); out = sys.argv[2]
SR = 44100; N = int(SR * seconds); bpm = 112; beat = 60 / bpm
buf = [0.0] * N
random.seed(7)

def note(freq, start, dur, vol, shape='pluck'):
    s0 = int(start * SR); n = int(dur * SR)
    for i in range(n):
        k = s0 + i
        if k >= N: break
        t = i / SR
        env = math.exp(-t * (6 if shape == 'pluck' else 3)) * min(1, t / 0.005)
        w = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(4 * math.pi * freq * t) + 0.15 * math.sin(6 * math.pi * freq * t)
        buf[k] += w * env * vol

def hz(midi): return 440 * 2 ** ((midi - 69) / 12)
chords = [[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60]]   # C G Am F
bar = 4 * beat; t = 0.0; i = 0
while t < seconds:
    ch = chords[i % 4]
    pattern = [ch[0], ch[1], ch[2], ch[1] + 12, ch[2], ch[1], ch[0] + 12, ch[2]]
    for j, m in enumerate(pattern):
        note(hz(m + 12), t + j * beat / 2, beat * 0.9, 0.16)
    for j in range(4):
        note(hz(ch[0] - 12), t + j * beat, beat * 0.8, 0.22, 'bass')
    for j in range(8):                      # nhịp nhẹ: tiếng "tách" ở phách lẻ
        if j % 2 == 1:
            s0 = int((t + j * beat / 2) * SR)
            for q in range(int(0.03 * SR)):
                if s0 + q < N: buf[s0 + q] += (random.random() * 2 - 1) * 0.05 * math.exp(-q / (0.006 * SR))
    t += bar; i += 1

peak = max(abs(x) for x in buf) or 1
with wave.open(out, 'w') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    fade = int(0.8 * SR)
    frames = bytearray()
    for k, x in enumerate(buf):
        g = min(1, k / (0.2 * SR), (N - k) / fade)
        frames += struct.pack('<h', int(max(-1, min(1, x / peak * 0.8 * g)) * 32767))
    w.writeframes(bytes(frames))
print('wrote', out)
