"""Âm thanh cho video: nhạc nền + tiếng hiệu ứng giống app + giọng đọc (say -v Linh), trộn thành một file wav."""
import hashlib, math, os, struct, subprocess, wave

SR = 44100

def read_wav(path):
    with wave.open(path) as w:
        n = w.getnframes(); ch = w.getnchannels(); sr = w.getframerate()
        data = struct.unpack(f'<{n * ch}h', w.readframes(n))
    if ch == 2: data = data[0::2]
    assert sr == SR, sr
    return [x / 32768 for x in data]

def write_wav(path, samples):
    peak = max(1.0, max(abs(x) for x in samples))
    with wave.open(path, 'w') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(x / peak * 32767)) for x in samples))

def tones(notes, volume, decay=6.0):
    """Giống SoundFX trong app: sóng sin + hoạ âm, bao âm tắt dần."""
    out = []
    for freq, dur in notes:
        n = int(dur * SR)
        for k in range(n):
            t = k / SR
            env = min(1, t / 0.006) * min(1, (n - k) / (0.01 * SR)) * math.exp(-t * decay)
            out.append((math.sin(2 * math.pi * freq * t) + 0.3 * math.sin(4 * math.pi * freq * t)) * env * volume)
    return out

SFX = {
    'tap': tones([(880, 0.05)], 0.12),
    'correct': tones([(1046.5, 0.09), (1318.5, 0.09), (1568.0, 0.2)], 0.28),
    'wrong': tones([(392.0, 0.14), (311.1, 0.28)], 0.24),
    'fanfare': tones([(523.25, 0.12), (659.25, 0.12), (783.99, 0.12), (1046.5, 0.4)], 0.28),
}

def speech(text, cache, kid=False):
    """Giọng Linh của macOS; giọng "bé" thì nâng cao độ."""
    key = hashlib.md5((text + str(kid)).encode()).hexdigest()[:10]
    wav = os.path.join(cache, f'say-{key}.wav')
    if not os.path.exists(wav):
        aiff = wav.replace('.wav', '.aiff')
        subprocess.run(['say', '-v', 'Linh', '-r', '185' if kid else '175', '-o', aiff, text], check=True)
        af = 'asetrate=44100*1.22,aresample=44100,atempo=0.95' if kid else 'aresample=44100'
        subprocess.run(['ffmpeg', '-y', '-hide_banner', '-loglevel', 'error', '-i', aiff, '-af', af, '-ac', '1', '-ar', str(SR), wav], check=True)
    return read_wav(wav)

def mix(total, music_path, cues, cache, out_path):
    """cues: [(giây, loại, nội dung)] với loại = sfx | say | kid."""
    track = [x * 0.30 for x in read_wav(music_path)]
    track += [0.0] * max(0, int(total * SR) - len(track))
    for at, kind, value in cues:
        if kind == 'sfx':
            clip, gain = SFX.get(value), 1.0
            if clip is None: continue
        else:
            clip, gain = speech(value, cache, kid=(kind == 'kid')), 0.9
        start = int(at * SR)
        for i, x in enumerate(clip):
            if 0 <= start + i < len(track): track[start + i] += x * gain
    write_wav(out_path, track[:int(total * SR)])
