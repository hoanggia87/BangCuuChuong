"""Bài "Mỗi tối đố con" cho fanpage: 1 ảnh bìa nằm ngang (1200×800) + các thẻ câu đố đứng (1080×1350).
Đăng nhiều ảnh trong một bài, ảnh bìa đứng đầu: Facebook xếp bìa to bên trên, thẻ nhỏ bên dưới.
Đáp án nằm ở đáy thẻ (ngoài ô vuông Facebook cắt trong lưới), người xem phải bấm vào mới thấy.
Chạy: python3 tools/fb/night_riddles.py     → social/do-con/bia-1.jpg, the-1..N.jpg
Cần: pip install pillow qrcode"""
import math
import os
import random

from PIL import Image, ImageDraw

from challenge import ICON, ROOT, font
from wheel import S, capy_sleeping, chubby_star, s

OUT = os.path.join(ROOT, 'social', 'do-con')
SKY_TOP, SKY_BOTTOM = (22, 32, 78), (44, 62, 128)
YELLOW, CREAM, LAVENDER = '#FBC93D', '#FFF3C4', '#B9C3F2'

# (câu đố 4 dòng, đáp án)
RIDDLES = [
    (['Trên trời sao sáng', 'Mỗi chòm chín sao', 'Ba chòm lấp lánh', 'Có bao nhiêu sao?'], '3 × 9 = 27 ngôi sao'),
    (['Hai chú nhện nhỏ', 'Tám chân mỗi chú', 'Giăng tơ cửa sổ', 'Đếm đủ mấy chân?'], '2 × 8 = 16 cái chân'),
    (['Bảy chú gà con', 'Mỗi chú hai chân', 'Lon ton ra sân', 'Đếm xem mấy chân?'], '7 × 2 = 14 cái chân'),
    (['Ba chú mèo con', 'Mỗi chú bốn chân', 'Rón rén lại gần', 'Tất cả mấy chân?'], '3 × 4 = 12 cái chân'),
    (['Ba bạn nắm tay', 'Mỗi bạn mười ngón', 'Xòe ra một lượt', 'Bao nhiêu ngón đây?'], '3 × 10 = 30 ngón tay'),
    (['Một tuần bảy ngày', 'Bé ngoan mỗi ngày', 'Bốn tuần như vậy', 'Mấy ngày ngoan đây?'], '4 × 7 = 28 ngày'),
]


def sky(w, h, seed):
    """Nền trời đêm: chuyển màu dọc, chấm sao nhỏ, vài ngôi sao lấp lánh 4 cánh."""
    img = Image.new('RGB', (w * S, h * S))
    dr = ImageDraw.Draw(img)
    for y in range(h * S):
        t = y / (h * S)
        dr.line([(0, y), (w * S, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(SKY_TOP, SKY_BOTTOM)))
    rnd = random.Random(seed)
    for _ in range(w * h // 9000):
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.choice([1.2, 1.6, 2.2])
        dr.ellipse(s(x - r, y - r, x + r, y + r), fill=rnd.choice(['#FFFFFF', '#DDE4FF', CREAM]))
    return img


def sparkle(dr, cx, cy, r, fill='white'):
    pts = []
    for i in range(8):
        rr = r if i % 2 == 0 else r * 0.22
        a = math.radians(-90 + i * 45)
        pts += [cx + rr * math.cos(a), cy + rr * math.sin(a)]
    dr.polygon(s(*pts), fill=fill)


def moon(img, cx, cy, r):
    """Trăng lưỡi liềm vàng: hình tròn bị khoét bởi hình tròn lệch."""
    m = Image.new('L', img.size, 0)
    d = ImageDraw.Draw(m)
    d.ellipse(s(cx - r, cy - r, cx + r, cy + r), fill=255)
    d.ellipse(s(cx - r * 0.45, cy - r * 1.15, cx + r * 1.45, cy + r * 0.75), fill=0)
    img.paste(Image.new('RGB', img.size, YELLOW), (0, 0), m)


def centered(dr, cx, y, text, f, fill, stroke=0, stroke_fill=None):
    dr.text(s(cx, y), text, font=f, fill=fill, anchor='mm', stroke_width=stroke * S, stroke_fill=stroke_fill)


def fit(dr, text, size, max_w):
    while dr.textlength(text, font=font(size * S)) / S > max_w:
        size -= 2
    return font(size * S)


def brand(img, cx, y, size=40):
    """Logo app + tên, căn giữa tại (cx, y)."""
    dr = ImageDraw.Draw(img)
    f = font(int(size * 0.75) * S)
    label = 'Cửu Chương Vui · học cửu chương miễn phí'
    tw = dr.textlength(label, font=f) / S
    x0 = cx - (tw + size + 14) / 2
    icon = Image.open(ICON).convert('RGBA').resize((size * S, size * S))
    mask = Image.new('L', icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size * S - 1, size * S - 1], int(size * 0.23) * S, fill=255)
    img.paste(icon, (int(x0 * S), int((y - size / 2) * S)), mask)
    dr.text(s(x0 + size + 14, y), label, font=f, fill=LAVENDER, anchor='lm')


def zzz(img, x, y):
    dr = ImageDraw.Draw(img)
    for sz, dx, dy in [(26, 0, 24), (34, 26, 0), (44, 58, -30)]:
        dr.text(s(x + dx, y + dy), 'z' if sz == 26 else 'Z', font=font(sz * S), fill=LAVENDER, anchor='mm')


def cover(path, seed=1):
    W, H = 1200, 800
    img = sky(W, H, seed)
    dr = ImageDraw.Draw(img)
    moon(img, 1080, 120, 62)
    for x, y, r in [(110, 110, 30), (300, 150, 18), (880, 70, 16), (140, 600, 22), (1080, 590, 26), (1150, 300, 14)]:
        sparkle(dr, x, y, r)
    centered(dr, W / 2, 250, 'Trước khi ngủ, thay vì lướt điện thoại', fit(dr, 'Trước khi ngủ, thay vì lướt điện thoại', 58, 1040), 'white')
    centered(dr, W / 2, 345, 'Mỗi tối 5 phút đố con một câu', font(74 * S), YELLOW, 4, SKY_TOP)
    centered(dr, W / 2, 440, 'Con thuộc cửu chương lúc nào không hay', fit(dr, 'Con thuộc cửu chương lúc nào không hay', 58, 1040), 'white')
    capy_sleeping(img, 470, 580)
    zzz(img, 700, 560)
    chubby_star(img, 820, 600, 46)
    brand(img, W / 2, 755, 38)
    img.resize((W, H), Image.LANCZOS).save(path, quality=92)


def card(path, lines, answer, seed):
    W, H = 1080, 1350
    img = sky(W, H, seed)
    dr = ImageDraw.Draw(img)
    moon(img, 900, 250, 70)
    for x, y, r in [(150, 230, 34), (1010, 420, 20), (70, 560, 18), (1000, 760, 22), (110, 880, 26), (980, 1060, 18)]:
        sparkle(dr, x, y, r)
    centered(dr, W / 2, 200, 'Mỗi tối đố con', font(46 * S), LAVENDER)
    dr.line(s(400, 238, 680, 238), fill=LAVENDER, width=2 * S)
    for i, line in enumerate(lines):
        centered(dr, W / 2, 400 + i * 120, line, font(82 * S), YELLOW)
    capy_sleeping(img, 330, 930)
    zzz(img, 560, 905)
    chubby_star(img, 760, 930, 50)
    # đáp án: ngoài ô vuông giữa (y 135–1215) mà Facebook cắt trong lưới
    dr.line(s(160, 1150, 920, 1150), fill=LAVENDER, width=2 * S)
    centered(dr, W / 2, 1218, f'Đáp án: {answer}', fit(dr, f'Đáp án: {answer}', 62, 900), 'white')
    brand(img, W / 2, 1300, 36)
    img.resize((W, H), Image.LANCZOS).save(path, quality=92)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    cover(os.path.join(OUT, 'bia-1.jpg'))
    for i, (lines, answer) in enumerate(RIDDLES, 1):
        card(os.path.join(OUT, f'the-{i}.jpg'), lines, answer, seed=i + 10)
    print(f'Đã vẽ 1 bìa + {len(RIDDLES)} thẻ vào {OUT}')
