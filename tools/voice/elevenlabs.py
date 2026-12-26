"""Thu giọng đọc cho app bằng ElevenLabs: 291 câu (đọc bảng, câu hỏi, câu hỏi ngược, câu báo sai,
20 câu chúc mừng khi đúng 5, 10, 15… câu liên tiếp).
Số được viết thành chữ để giọng đọc không đọc sai. Mỗi câu ra 1 tệp .m4a (AAC mono), đã cắt khoảng lặng
và chỉnh âm lượng đều nhau.

Khoá lấy từ biến môi trường (không ghi vào repo): ELEVENLABS_API_KEY.
Giọng: ELEVENLABS_VOICE_ID (mặc định hmFd9o2cAm591QXCRbgD), model: ELEVENLABS_MODEL (mặc định eleven_v3).

Chạy:
  python3 tools/voice/elevenlabs.py --sample <thư mục>   # vài câu mẫu để nghe thử
  python3 tools/voice/elevenlabs.py --all BangCuuChuong/Resources/Voice   # đủ 291 câu (bỏ qua tệp đã có)
Cần: ffmpeg"""
import json
import os
import time
from concurrent.futures import ThreadPoolExecutor
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request

DIGITS = ['không', 'một', 'hai', 'ba', 'bốn', 'năm', 'sáu', 'bảy', 'tám', 'chín']


def words(n: int) -> str:
    """Số 0–100 thành chữ, đúng cách đọc: hai mươi mốt, hai mươi tư, mười lăm, năm mươi."""
    if n < 10:
        return DIGITS[n]
    if n == 100:
        return 'một trăm'
    tens, unit = divmod(n, 10)
    head = 'mười' if tens == 1 else f'{DIGITS[tens]} mươi'
    if unit == 0:
        return head
    tail = {1: 'mốt' if tens > 1 else 'một', 4: 'tư' if tens > 1 else 'bốn', 5: 'lăm'}.get(unit, DIGITS[unit])
    return f'{head} {tail}'


def cap(s: str) -> str:
    return s[0].upper() + s[1:]


def lines():
    """(tên tệp, câu đọc). Tên tệp khớp với Speaker trong app: f_ = đọc bảng, p_ = câu hỏi, m_ = câu hỏi ngược."""
    out = []
    for t in range(1, 10):
        for m in range(1, 11):
            p = t * m
            out.append((f'f_{t}_{m}', cap(f'{words(t)} nhân {words(m)} bằng {words(p)}.')))
            out.append((f'p_{t}_{m}', cap(f'{words(t)} nhân {words(m)} bằng mấy?')))
            out.append((f'm_{t}_{m}', cap(f'{words(t)} nhân mấy bằng {words(p)}?')))
    out.append(('wrong', 'Chưa đúng rồi, thử lại nhé!'))
    out += [(f'cheer_{i:02d}', text) for i, text in enumerate(CHEERS, 1)]
    return out


# Câu chúc mừng khi đúng 5, 10, 15… câu liên tiếp. App đọc danh sách này từ cheers.json.
CHEERS = [
    'Quá đỉnh luôn!',
    'Xuất sắc!',
    'Tuyệt vời luôn con ơi!',
    'Giỏi quá đi mất!',
    'Đỉnh của chóp!',
    'Chuẩn không cần chỉnh!',
    'Siêu sao toán học đây rồi!',
    'Con làm tốt lắm, cứ thế phát huy nhé!',
    'Hay quá, tiếp tục nào!',
    'Không sai câu nào, giỏi ghê!',
    'Nhanh như chớp luôn!',
    'Mười điểm cho con!',
    'Tuyệt cú mèo!',
    'Ôi, con giỏi thật đấy!',
    'Quá xịn luôn con ơi!',
    'Ba mẹ sẽ tự hào lắm đấy!',
    'Cao thủ cửu chương là đây!',
    'Đúng hết luôn, quá giỏi!',
    'Con là nhất!',
    'Tuyệt vời, sắp thành cao thủ rồi!',
]


VOICE = 'hmFd9o2cAm591QXCRbgD'
SAMPLE = ['p_7_6', 'f_7_6', 'm_7_6', 'f_9_9', 'f_5_5', 'f_4_6', 'f_2_1', 'f_3_7', 'wrong']


def tts(text: str) -> bytes:
    key, voice = os.environ['ELEVENLABS_API_KEY'], os.environ.get('ELEVENLABS_VOICE_ID') or VOICE
    model = os.environ.get('ELEVENLABS_MODEL') or 'eleven_v3'
    if text in CHEERS and model == 'eleven_v3':
        text = '[excited] ' + text
    body = {'text': text, 'model_id': model, 'voice_settings': {'stability': 0.5, 'similarity_boost': 0.75}}
    if 'v2_5' in model:
        body['language_code'] = 'vi'
    req = urllib.request.Request(
        f'https://api.elevenlabs.io/v1/text-to-speech/{voice}?output_format=mp3_44100_128',
        data=json.dumps(body).encode(), method='POST',
        headers={'xi-api-key': key, 'Content-Type': 'application/json', 'Accept': 'audio/mpeg'})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def finish(mp3: bytes, dst: str):
    """Cắt lặng đầu/cuối (chừa 60 ms), chỉnh âm lượng đều, AAC mono 64 kbps."""
    with tempfile.NamedTemporaryFile(suffix='.mp3', delete=False) as f:
        f.write(mp3)
        src = f.name
    trim = ('silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.06,'
            'areverse,silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.08,areverse,'
            'loudnorm=I=-16:TP=-1.5:LRA=11')
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', src, '-af', trim, '-ac', '1', '-ar', '44100',
                    '-c:a', 'aac', '-b:a', '64k', dst], check=True)
    os.unlink(src)


def render(names, out_dir, workers=2):
    """Thu các câu còn thiếu, 2 câu song song; gặp 409 hoặc 429 (quá nhiều yêu cầu cùng lúc) thì chờ rồi thử lại."""
    os.makedirs(out_dir, exist_ok=True)
    table = dict(lines())

    def one(name):
        dst = os.path.join(out_dir, f'{name}.m4a')
        if os.path.exists(dst):
            return
        for attempt in range(5):
            try:
                finish(tts(table[name]), dst)
                print(name, table[name], flush=True)
                return
            except urllib.error.HTTPError as e:
                if e.code not in (409, 429) or attempt == 4:
                    raise
                time.sleep(3 * (attempt + 1))

    with ThreadPoolExecutor(workers) as pool:
        list(pool.map(one, names))
    with open(os.path.join(out_dir, 'cheers.json'), 'w') as f:
        json.dump(CHEERS, f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    mode, out = sys.argv[1], sys.argv[2]
    render(SAMPLE if mode == '--sample' else [n for n, _ in lines()], out)
