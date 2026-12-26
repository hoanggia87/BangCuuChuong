"""Ảnh bìa TikTok (1080×1920) cho 20 video: một khung hình thật của video + câu móc chữ to kiểu nhãn dán.
Chữ nằm trong vùng giữa 3:4 (y 240–1680) để lưới hồ sơ TikTok không cắt mất.
Ghi ra social/tiktok/bia-vXX.jpg và social/tiktok/vXX.mp4 (video có ảnh bìa ở 0,5 giây đầu,
để chọn làm ảnh bìa khi TikTok không cho tải ảnh bìa riêng).
Chạy: python3 tools/fb/tiktok_covers.py [v03 v16 ...]     Cần: pillow, qrcode, ffmpeg"""
import os
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw

from challenge import INK, ROOT, font
from wheel import CORAL, GREEN_DARK, S, chubby_star

REELS = os.path.join(ROOT, 'social', 'reels')
OUT = os.path.join(ROOT, 'social', 'tiktok')
W, H = 1080, 1920

# video: (giây lấy khung hình, dòng 1, dòng 2, màu dòng 2)
COVERS = {
    'v01': (9.0, 'CHỈ CẦN NÓI', 'app tự chấm!', GREEN_DARK),
    'v02': (8.0, 'HỌC · LUYỆN · THI', '1 app miễn phí', GREEN_DARK),
    'v03': (8.0, 'BẢNG 9', 'con mất mấy giây?', CORAL),
    'v04': (8.0, 'SAI CŨNG', 'KHÔNG SAO!', CORAL),
    'v05': (8.0, 'AI NHANH NHẤT?', 'bảng xếp hạng', GREEN_DARK),
    'v06': (8.0, '4 × 3', 'nghĩa là gì?', CORAL),
    'v07': (9.0, 'ĐÚNG 5 CÂU', 'là có pháo hoa!', CORAL),
    'v08': (8.0, 'CON THUỘC', 'phép nào rồi?', GREEN_DARK),
    'v09': (8.0, 'CHE VỞ', 'đọc thuộc lòng', GREEN_DARK),
    'v10': (8.0, '5 × ? = 15', 'nhanh nào!', CORAL),
    'v11': (8.0, 'APP ĐỌC TO', 'từng câu hỏi', GREEN_DARK),
    'v12': (8.0, 'LUYỆN BẰNG', 'GIỌNG NÓI', CORAL),
    'v13': (8.0, '5 GIÂY', 'con kịp không?', CORAL),
    'v14': (10.0, 'CÂU NÀO SAI?', 'ôn lại ngay', GREEN_DARK),
    'v15': (8.0, 'BA MẸ THỬ', 'bảng 7 nào!', CORAL),
    'v16': (8.0, 'MẸO BẢNG 9', 'nhớ trong 10 giây', CORAL),
    'v17': (8.0, 'BẤM 1 NÚT', 'đọc cả bảng', GREEN_DARK),
    'v18': (9.0, 'VÌ SAO', '7 × 6 = 42?', CORAL),
    'v19': (8.0, 'CON CÓ BỊ', 'LỪA KHÔNG?', CORAL),
    'v20': (8.0, 'NÓI HẾT BẢNG 5', 'mấy giây?', CORAL),
}


def frame(video, t):
    with tempfile.NamedTemporaryFile(suffix='.png', delete=False) as f:
        path = f.name
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(t), '-i', video, '-frames:v', '1', path], check=True)
    img = Image.open(path).convert('RGB').resize((W * S, H * S), Image.LANCZOS)
    os.unlink(path)
    return img


def sticker_line(dr, text, cy, size, color, max_w=980):
    while size > 60 and dr.textlength(text, font=font(size * S)) / S > max_w:
        size -= 4
    f = font(size * S)
    st = max(10, size // 9)
    dr.text((W / 2 * S, (cy + 10) * S), text, font=f, fill=INK, anchor='mm', stroke_width=st * S, stroke_fill=INK)
    dr.text((W / 2 * S, cy * S), text, font=f, fill=color, anchor='mm', stroke_width=st * S, stroke_fill='white')
    return size


def render(vid):
    t, l1, l2, c2 = COVERS[vid]
    img = frame(os.path.join(REELS, f'{vid}.mp4'), t)
    # làm nhạt khung hình một chút cho chữ nổi
    img = Image.blend(img, Image.new('RGB', img.size, '#FFF8EC'), 0.28)
    dr = ImageDraw.Draw(img)
    s1 = sticker_line(dr, l1, 520, 190, INK if c2 != INK else GREEN_DARK)
    sticker_line(dr, l2, 520 + s1 * 0.55 + 70, 120, c2)
    chubby_star(img, 930, 330, 74)
    out = os.path.join(OUT, f'bia-{vid}.jpg')
    img.resize((W, H), Image.LANCZOS).save(out, quality=90)
    return out


def with_cover(vid, cover):
    """Video TikTok: ảnh bìa 0,5 giây rồi tới video gốc (tiếng lùi 0,5 giây)."""
    src, dst = os.path.join(REELS, f'{vid}.mp4'), os.path.join(OUT, f'{vid}.mp4')
    has_audio = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'a', '-show_entries', 'stream=index',
                                '-of', 'csv=p=0', src], capture_output=True, text=True).stdout.strip() != ''
    fc = '[0:v]scale=1080:1920,fps=30,format=yuv420p,setsar=1[c];[1:v]fps=30,format=yuv420p,setsar=1[v];[c][v]concat=n=2:v=1:a=0[ov]'
    cmd = ['ffmpeg', '-v', 'error', '-y', '-loop', '1', '-t', '0.5', '-i', cover, '-i', src]
    if has_audio:
        fc += ';[1:a]adelay=500|500[oa]'
        cmd += ['-filter_complex', fc, '-map', '[ov]', '-map', '[oa]', '-c:a', 'aac', '-b:a', '128k']
    else:
        cmd += ['-filter_complex', fc, '-map', '[ov]']
    cmd += ['-c:v', 'libx264', '-preset', 'medium', '-crf', '21', '-movflags', '+faststart', dst]
    subprocess.run(cmd, check=True)
    return dst


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for vid in [a for a in sys.argv[1:] if not a.startswith('--')] or sorted(COVERS):
        cover = render(vid)
        print(cover, with_cover(vid, cover) if '--no-video' not in sys.argv else '')
