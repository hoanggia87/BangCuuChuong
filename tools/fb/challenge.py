"""Thử thách toán nhỏ cho fanpage: sinh đề (cố định theo số thứ tự), tính đáp án, vẽ ảnh 1080×1080 theo phong cách app.
Mỗi ngày 4 bài (sáng, trưa, chiều, tối). Bài số N luôn ra đúng một đề, nên bài sau công bố được đáp án bài trước.
Xem thử: python3 tools/fb/challenge.py 1 2 3 4   (ảnh ghi vào /tmp hoặc thư mục cho bởi CHALLENGE_OUT)"""
import json
import os
import random
import sys
from datetime import date, datetime, timedelta, timezone

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
FONT = os.path.join(HERE, 'fonts', 'Nunito.ttf')
ICON = os.path.join(ROOT, 'docs', 'fanpage', 'avatar.png')

START = date(2026, 12, 24)          # ngày đăng thử thách #1 (bài sáng)
SLOTS = ['sáng', 'trưa', 'chiều', 'tối']
VN = timezone(timedelta(hours=7))
STORE = 'https://apps.apple.com/vn/app/id6849432709'

SUN, SUN_LIGHT, CREAM = '#F9B442', '#FCC86A', '#FFF8EC'
INK, GREEN, OCHRE = '#262B28', '#2F8F68', '#C08A2B'
MUL, MINUS = '×', '−'


# ---------------------------------------------------------------- đề và đáp án

def number_for(day: date, slot: int) -> int:
    return (day - START).days * 4 + slot + 1


def slot_now(now: datetime | None = None) -> tuple[date, int]:
    """Bài nào đến giờ đăng (theo giờ Việt Nam). Cron của GitHub có thể trễ, nên chia theo khoảng giờ."""
    now = (now or datetime.now(VN)).astimezone(VN)
    h = now.hour + now.minute / 60
    slot = 0 if h < 10 else 1 if h < 14.5 else 2 if h < 19.5 else 3
    return now.date(), slot


def problem(n: int) -> dict:
    """Đề số n: tokens (để vẽ), text (để viết), answer, why (cách giải ngắn)."""
    r = random.Random(f'cuuchuongvui-{n}')
    kinds = ['order', 'order', 'missing', 'paren', 'chain', 'order2']
    kind = kinds[(n * 7 + r.randrange(6)) % len(kinds)]
    d = lambda lo=2, hi=9: r.randint(lo, hi)

    while True:
        if kind == 'order':            # a + b − c × e  (bẫy thứ tự phép tính)
            a, b, c, e = d(1, 9), d(1, 9), d(1, 4), d(2, 5)
            ans = a + b - c * e
            if ans < 0:
                continue
            toks = [a, '+', b, MINUS, c, MUL, e]
            why = f'Nhân trước: {c} {MUL} {e} = {c * e}, rồi {a} + {b} {MINUS} {c * e} = {ans}.'
        elif kind == 'order2':         # a + b × c
            a, b, c = d(1, 9), d(), d()
            ans = a + b * c
            toks = [a, '+', b, MUL, c]
            why = f'Nhân trước: {b} {MUL} {c} = {b * c}, rồi {a} + {b * c} = {ans}.'
        elif kind == 'missing':        # a × ? = p
            a, b = d(), d()
            ans = b
            toks = [a, MUL, '?', '=', a * b]
            why = f'{a} {MUL} {b} = {a * b}, nên số cần tìm là {b}.'
        elif kind == 'paren':          # (a + b) × c  hoặc (a − b) × c
            a, b, c = d(1, 9), d(1, 9), d()
            if r.random() < 0.5 and a > b:
                ans, toks, inner = (a - b) * c, ['(', a, MINUS, b, ')', MUL, c], a - b
                why = f'Trong ngoặc trước: {a} {MINUS} {b} = {inner}, rồi {inner} {MUL} {c} = {ans}.'
            else:
                if a + b > 10:
                    continue
                ans, toks, inner = (a + b) * c, ['(', a, '+', b, ')', MUL, c], a + b
                why = f'Trong ngoặc trước: {a} + {b} = {inner}, rồi {inner} {MUL} {c} = {ans}.'
        else:                          # a × b × c (nhỏ)
            a, b, c = d(2, 5), d(2, 5), d(2, 4)
            ans = a * b * c
            toks = [a, MUL, b, MUL, c]
            why = f'{a} {MUL} {b} = {a * b}, rồi {a * b} {MUL} {c} = {ans}.'
        if 0 <= ans <= 120:
            break

    toks = [str(t) for t in toks]
    text = ' '.join(toks).replace('( ', '(').replace(' )', ')')
    if kind != 'missing':
        text += ' = ?'
    return {'n': n, 'kind': kind, 'tokens': toks, 'text': text, 'answer': ans, 'why': why}


# ---------------------------------------------------------------- lời đăng

CTA = json.load(open(os.path.join(ROOT, 'social', 'cta.json'), encoding='utf-8'))
SLOT_TIMES = ['7:30 sáng', '12:00 trưa', '17:00 chiều', '21:30 tối']


def follow_line(n: int) -> str:
    """Lời mời theo dõi trang: xen kẽ giữa nhắc giờ thử thách kế tiếp và các câu chung."""
    if n % 2:
        nxt = SLOT_TIMES[n % 4]   # bài n ở buổi (n-1)%4, bài kế ở buổi n%4
        return f'Bấm Theo dõi Cửu Chương Vui để không bỏ lỡ thử thách tiếp theo lúc {nxt}!'
    return CTA[(n // 2) % len(CTA)]


HOOKS = [
    'Bạn ra bao nhiêu? Bình luận đáp án nhé!',
    'Thử tính nhanh trong 5 giây, rồi bình luận đáp án!',
    'Gọi con cùng làm, ai ra trước? Bình luận đáp án nhé!',
    'Đáp án của bạn là mấy? Để lại bình luận nhé!',
]


def caption(n: int) -> str:
    p = problem(n)
    lines = [f'Thử thách #{n}: {p["text"]}', HOOKS[n % len(HOOKS)]]
    if p['kind'] in ('order', 'order2'):
        lines.append('Nhìn thì dễ, nhưng hay nhầm thứ tự phép tính đấy!')
    if n > 1:
        prev = problem(n - 1)
        lines += ['', f'Đáp án thử thách #{n - 1}: {prev["text"].replace(" = ?", "")} '
                      f'{"= " + str(prev["answer"]) if prev["kind"] != "missing" else "→ ? = " + str(prev["answer"])}',
                  prev['why']]
    lines += ['', follow_line(n),
              f'Luyện bảng cửu chương miễn phí với app Cửu Chương Vui (iPhone, iPad): {STORE}',
              '', '#ThửTháchToán #BảngCửuChương #CửuChươngVui #HọcToán']
    return '\n'.join(lines)


# ---------------------------------------------------------------- vẽ ảnh

def font(size: int, weight: int = 900) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(FONT, size)
    try:
        f.set_variation_by_axes([weight])
    except Exception:
        pass
    return f


def render(n: int, path: str) -> str:
    p = problem(n)
    W = H = 1080
    img = Image.new('RGB', (W, H), SUN)
    dr = ImageDraw.Draw(img)
    dr.ellipse([640, -420, 1440, 380], fill=SUN_LIGHT)
    dr.ellipse([-360, 760, 360, 1480], fill=SUN_LIGHT)

    # Nhãn "THỬ THÁCH #N"
    label = f'THỬ THÁCH #{n}'
    f_label = font(46)
    lw = dr.textlength(label, font=f_label)
    x0, y0 = (W - lw) / 2 - 34, 92
    dr.rounded_rectangle([x0, y0 + 8, x0 + lw + 68, y0 + 88], 44, fill=INK)
    dr.rounded_rectangle([x0, y0, x0 + lw + 68, y0 + 80], 40, fill=GREEN, outline=INK, width=5)
    dr.text((W / 2, y0 + 40), label, font=f_label, fill='white', anchor='mm')

    # Khung kem dày như nút trong app
    card = [90, 230, 990, 770]
    dr.rounded_rectangle([card[0], card[1] + 16, card[2], card[3] + 16], 56, fill=INK)
    dr.rounded_rectangle(card, 56, fill=CREAM, outline=INK, width=6)

    # Biểu thức: số màu mực, dấu màu xanh, "?" trong ô đứt nét màu vàng đất
    toks = p['tokens'] + ([] if p['kind'] == 'missing' else ['=', '?'])
    size = 170
    while True:
        f_big = font(size)
        gap = size * 0.16
        widths = [(size * 0.95 if t == '?' else dr.textlength(t, font=f_big)) for t in toks]
        # khoảng cách sau mỗi ký hiệu: sát lại bên trong dấu ngoặc
        gaps = [0 if (t == '(' or (i + 1 < len(toks) and toks[i + 1] == ')')) else gap for i, t in enumerate(toks)]
        total = sum(widths) + sum(gaps[:-1])
        if total <= 820 or size <= 80:
            break
        size -= 6
    x, cy = (W - total) / 2, (card[1] + card[3]) / 2 - 6
    for t, w, g in zip(toks, widths, gaps):
        if t == '?':
            bx = [x, cy - size * 0.55, x + w, cy + size * 0.55]
            dr.rounded_rectangle(bx, 26, fill='#FCEFD6')
            dash(dr, bx, OCHRE, 7, 26)
            dr.text(((bx[0] + bx[2]) / 2, cy), '?', font=f_big, fill=OCHRE, anchor='mm')
        else:
            color = GREEN if t in ('+', MINUS, MUL, '=') else INK
            dr.text((x, cy), t, font=f_big, fill=color, anchor='lm')
        x += w + g

    # Lời mời bình luận
    dr.text((W / 2, 862), 'Bạn ra bao nhiêu? Bình luận nhé!', font=font(52), fill=INK, anchor='mm')

    # Logo + tên app
    icon = Image.open(ICON).convert('RGBA').resize((84, 84))
    mask = Image.new('L', (84, 84), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 83, 83], 20, fill=255)
    brand = 'Cửu Chương Vui'
    f_brand = font(40)
    bw = 84 + 18 + dr.textlength(brand, font=f_brand)
    bx = (W - bw) / 2
    img.paste(icon, (int(bx), 940), mask)
    dr.text((bx + 102, 982), brand, font=f_brand, fill=INK, anchor='lm')

    img.save(path, quality=92)
    return path


def dash(dr: ImageDraw.ImageDraw, box, color, width, radius):
    """Viền đứt nét (vẽ đơn giản theo 4 cạnh thẳng, góc bo để trống)."""
    x0, y0, x1, y1 = box
    seg, gapl = 22, 14
    for (ax, ay, bx, by) in [(x0 + radius, y0, x1 - radius, y0), (x0 + radius, y1, x1 - radius, y1),
                             (x0, y0 + radius, x0, y1 - radius), (x1, y0 + radius, x1, y1 - radius)]:
        length = max(abs(bx - ax), abs(by - ay))
        t = 0.0
        while t < length:
            e = min(t + seg, length)
            if ay == by:
                dr.line([(ax + t, ay), (ax + e, ay)], fill=color, width=width)
            else:
                dr.line([(ax, ay + t), (ax, ay + e)], fill=color, width=width)
            t += seg + gapl
    for cx, cy, start in [(x0 + radius, y0 + radius, 180), (x1 - radius, y0 + radius, 270),
                          (x1 - radius, y1 - radius, 0), (x0 + radius, y1 - radius, 90)]:
        dr.arc([cx - radius, cy - radius, cx + radius, cy + radius], start + 25, start + 65, fill=color, width=width)


if __name__ == '__main__':
    out = os.environ.get('CHALLENGE_OUT', '/tmp')
    for arg in sys.argv[1:] or ['1']:
        n = int(arg)
        path = render(n, os.path.join(out, f'thu-thach-{n}.jpg'))
        print(path)
        print(caption(n))
        print('---')
