"""Bảng cửu chương dạng vòng tròn (1080×1080), mỗi bảng một màu: vòng trong là thừa số 1–9,
vòng ngoài là kết quả, giữa là "N×". Font Nunito (gần giống font tròn của app); góc dưới phải có mã QR tải app.
Chạy: python3 tools/fb/wheel.py            (vẽ đủ 9 bảng vào social/bang-tron/)
      python3 tools/fb/wheel.py 2 7        (chỉ vẽ bảng 2 và 7)
Cần: pip install pillow qrcode"""
import math
import os
import sys

import qrcode
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from challenge import ICON, INK, MUL, ROOT, STORE, font

OUT = os.path.join(ROOT, 'social', 'bang-tron')
S = 2                                   # vẽ gấp đôi rồi thu nhỏ cho viền mịn
W = 1080
CX, CY = 540, 650                       # tâm vòng tròn
R_OUT, R_MID, R_IN = 370, 240, 122      # bán kính: vòng kết quả, vòng thừa số, tâm
TITLE_Y, TITLE_R = 250, 640               # chân chữ tiêu đề ở đỉnh cung, bán kính cung (cong thoải)
CORAL, GREEN_DARK, SUN, PINK, BLUE = '#E4573D', '#226F50', '#FBC93D', '#F27BB5', '#5BB4F0'

# Mỗi bảng một màu: (vòng ngoài, vòng trong, màu đậm cho khung + chữ, nền)
PALETTE = {
    1: ('#F48A73', '#FCD8CE', '#D94A30', '#FFF4EF'),   # đỏ san hô
    2: ('#F7A45A', '#FDE3C4', '#D9750F', '#FFF7EC'),   # cam
    3: ('#FBCB45', '#FFF0B8', '#C08A00', '#FFFBEA'),   # vàng
    4: ('#6CC79B', '#D6F1E2', '#2F8F68', '#F1FAF5'),   # xanh lá (màu app)
    5: ('#5CCFCB', '#CFF3F1', '#108A8A', '#EEFBFA'),   # xanh ngọc
    6: ('#7DB8F5', '#D7E9FD', '#2D6FD0', '#F0F6FF'),   # xanh dương
    7: ('#A98BEB', '#E6DCFB', '#6A45C9', '#F7F3FF'),   # tím
    8: ('#F27BB5', '#FBD5E8', '#D23C8C', '#FFF2F8'),   # hồng
    9: ('#A6D85A', '#E7F5D0', '#5E9E1B', '#F7FCEE'),   # xanh nõn chuối
}
DECOR = [PINK, BLUE, SUN, '#A98BEB', '#6CC79B']


def s(*v):
    return [x * S for x in v]


def polar(r, deg, cx=CX, cy=CY):
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)


def disc(dr, r, **kw):
    dr.ellipse(s(CX - r, CY - r, CX + r, CY + r), **kw)


# ---------------------------------------------------------------- hình trang trí

def face(dr, cx, cy, r):
    """Mắt, má hồng, miệng cười."""
    for ex in (-1, 1):
        dr.ellipse(s(cx + ex * r * 0.32 - r * 0.08, cy - r * 0.16, cx + ex * r * 0.32 + r * 0.08, cy + r * 0.02), fill=INK)
        dr.ellipse(s(cx + ex * r * 0.52 - r * 0.12, cy + r * 0.08, cx + ex * r * 0.52 + r * 0.12, cy + r * 0.22), fill='#F59A9A')
    dr.arc(s(cx - r * 0.17, cy - r * 0.02, cx + r * 0.17, cy + r * 0.26), 15, 165, fill=INK, width=max(2, int(r * 0.07)) * S)


def star(dr, cx, cy, r, fill, smile=False, rot=0):
    pts = [polar(r if i % 2 == 0 else r * 0.5, -90 + rot + i * 36, cx, cy) for i in range(10)]
    dr.polygon(s(*[c for p in pts for c in p]), fill=fill)
    if smile:
        face(dr, cx, cy + r * 0.08, r * 0.62)


def heart(dr, cx, cy, r, fill):
    dr.ellipse(s(cx - r, cy - r * 0.7, cx + r * 0.05, cy + r * 0.35), fill=fill)
    dr.ellipse(s(cx - r * 0.05, cy - r * 0.7, cx + r, cy + r * 0.35), fill=fill)
    dr.polygon(s(cx - r * 0.96, cy - r * 0.02, cx + r * 0.96, cy - r * 0.02, cx, cy + r), fill=fill)


def cloud(dr, cx, cy, r):
    for dx, dy, rr in [(-0.55, 0.12, 0.5), (0.0, -0.15, 0.66), (0.58, 0.1, 0.5)]:
        dr.ellipse(s(cx + (dx - rr) * r, cy + (dy - rr) * r, cx + (dx + rr) * r, cy + (dy + rr) * r), fill='white', outline=BLUE, width=4 * S)
    dr.rounded_rectangle(s(cx - 0.9 * r, cy, cx + 0.9 * r, cy + 0.6 * r), int(0.3 * r) * S, fill='white', outline=BLUE, width=4 * S)
    for dx, dy, rr in [(-0.55, 0.12, 0.46), (0.0, -0.15, 0.62), (0.58, 0.1, 0.46)]:     # che đường viền bên trong
        dr.ellipse(s(cx + (dx - rr) * r, cy + (dy - rr) * r, cx + (dx + rr) * r, cy + (dy + rr) * r), fill='white')
    dr.rectangle(s(cx - 0.84 * r, cy, cx + 0.84 * r, cy + 0.54 * r), fill='white')
    face(dr, cx, cy + r * 0.12, r * 0.55)


def rainbow(dr, cx, cy, r):
    for i, c in enumerate([CORAL, '#F7A45A', SUN, '#6CC79B', BLUE]):
        rr = r - i * r * 0.14
        dr.arc(s(cx - rr, cy - rr, cx + rr, cy + rr), 180, 360, fill=c, width=int(r * 0.15) * S)
    for side in (-1, 1):
        x = cx + side * r * 0.72
        dr.ellipse(s(x - r * 0.36, cy - r * 0.2, x + r * 0.36, cy + r * 0.22), fill='white')


def plus(dr, cx, cy, r, fill):
    w = r * 0.38
    dr.rounded_rectangle(s(cx - r, cy - w, cx + r, cy + w), int(w) * S, fill=fill)
    dr.rounded_rectangle(s(cx - w, cy - r, cx + w, cy + r), int(w) * S, fill=fill)


def sparks(dr, cx, cy, side):
    for ang in (-40, 0, 40):
        a = ang if side > 0 else 180 - ang
        dr.line(s(*polar(10, a, cx, cy), *polar(34, a, cx, cy)), fill=SUN, width=8 * S)


def books(dr, x, y):
    for i, c in enumerate(['#4FA34B', PINK, '#4C96EC']):
        by, dx = y - i * 38, (-6, 8, -2)[i]
        dr.rounded_rectangle(s(x + dx, by, x + dx + 138, by + 36), 9 * S, fill=c)
        dr.rounded_rectangle(s(x + dx + 104, by + 7, x + dx + 134, by + 29), 4 * S, fill='white')


def pencil(img, x, y):
    layer = Image.new('RGBA', (210 * S, 56 * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle(s(0, 10, 38, 46), 10 * S, fill='#F48FB1')
    d.rectangle(s(28, 10, 44, 46), fill='#C9CED6')
    d.rectangle(s(44, 10, 162, 46), fill=SUN)
    d.rectangle(s(44, 24, 162, 32), fill='#F5B323')
    d.polygon(s(162, 10, 202, 28, 162, 46), fill='#F6D9B0')
    d.polygon(s(190, 22.6, 202, 28, 190, 33.4), fill=INK)
    layer = layer.rotate(48, expand=True, resample=Image.BICUBIC)
    img.paste(layer, (int(x * S), int(y * S)), layer)


CAPY, CAPY_DARK, CAPY_LINE, BLUSH = '#EE9F62', '#CF7643', '#4A2A1E', '#F38B7C'


def sticker(shapes, size, outline=5):
    """Hình khối hợp từ nhiều hình (trả về mặt nạ L), kèm mặt nạ viền dày `outline` px."""
    m = Image.new('L', (size[0] * S, size[1] * S), 0)
    d = ImageDraw.Draw(m)
    for kind, box, *rest in shapes:
        box = s(*box)
        if kind == 'e':
            d.ellipse(box, fill=255)
        else:
            d.rounded_rectangle(box, rest[0] * S, fill=255)
    k = outline * S * 2 + 1
    return m, m.filter(ImageFilter.MaxFilter(k))


def capy_layer(shapes, size, details):
    body, ring = sticker(shapes, size)
    layer = Image.new('RGBA', body.size, (0, 0, 0, 0))
    layer.paste(Image.new('RGBA', body.size, CAPY_LINE), (0, 0), ring)
    layer.paste(Image.new('RGBA', body.size, CAPY), (0, 0), body)
    d = ImageDraw.Draw(layer)
    for kind, box, color, *rest in details:
        if kind == 'clip':          # mảng màu đậm ở mõm, chỉ trong phạm vi thân
            m = Image.new('L', body.size, 0)
            ImageDraw.Draw(m).ellipse(s(*box), fill=255)
            layer.paste(Image.new('RGBA', body.size, color), (0, 0), ImageChops.multiply(m, body))
        elif kind == 'e':
            d.ellipse(s(*box), fill=color)
        elif kind == 'arc':
            d.arc(s(*box), rest[0], rest[1], fill=color, width=rest[2] * S)
        elif kind == 'line':
            d.line(s(*box), fill=color, width=rest[0] * S)
    return layer


def capy_sitting(img, x, y):
    """Capybara ngồi, nhìn sang phải, trái tim trên đầu (tự vẽ)."""
    w, h = 220, 220
    shapes = [('e', (18, 86, 170, 216)), ('r', (30, 74, 168, 212), 60), ('r', (72, 30, 210, 124), 46),
              ('e', (88, 18, 118, 48))]
    det = [('clip', (156, 44, 230, 128), CAPY_DARK),
           ('e', (96, 26, 111, 41), CAPY_DARK),
           ('e', (138, 58, 150, 72), INK),
           ('e', (124, 80, 148, 94), BLUSH),
           ('line', (196, 66, 202, 74), INK, 3),
           ('arc', (100, 122, 168, 196), CAPY_LINE, 100, 200, 4),
           ('line', (126, 198, 128, 214), CAPY_LINE, 4)]
    layer = capy_layer(shapes, (w, h), det)
    img.paste(layer, (int(x * S), int(y * S)), layer)
    heart(ImageDraw.Draw(img), x + 140, y + 0, 18, '#F0506E')


def capy_sleeping(img, x, y):
    """Capybara nằm ngủ nhìn sang phải: đầu vuông to, mõm đậm, tai tròn, chân ngắn, quả quýt trên đầu, chữ zZZ."""
    w, h = 250, 160
    shapes = [('r', (8, 58, 178, 146), 44),            # thân
              ('r', (124, 32, 244, 128), 40),          # đầu vuông to
              ('e', (138, 16, 166, 44)),               # tai
              ('r', (34, 126, 68, 152), 12),           # chân sau
              ('r', (134, 122, 172, 152), 12)]         # chân trước
    det = [('clip', (206, 38, 290, 140), CAPY_DARK),   # mõm
           ('e', (146, 24, 158, 36), CAPY_DARK),       # trong tai
           ('arc', (164, 56, 190, 76), INK, 20, 160, 5),   # mắt nhắm
           ('e', (226, 54, 235, 63), INK),             # lỗ mũi
           ('arc', (216, 90, 238, 108), INK, 30, 150, 3),  # miệng cười
           ('e', (160, 84, 188, 98), BLUSH),           # má hồng
           ('arc', (24, 78, 100, 152), CAPY_LINE, 200, 290, 4),   # đùi sau
           ('line', (134, 136, 134, 150), CAPY_LINE, 0)]
    layer = capy_layer(shapes, (w, h), det)
    img.paste(layer, (int(x * S), int(y * S)), layer)
    dr = ImageDraw.Draw(img)
    ox, oy, r = x + 188, y + 20, 15                    # quả quýt trên đầu
    dr.ellipse(s(ox - r - 3, oy - r - 3, ox + r + 3, oy + r + 3), fill=CAPY_LINE)
    dr.ellipse(s(ox - r, oy - r, ox + r, oy + r), fill='#FF9F1C')
    dr.ellipse(s(ox - 8, oy - 9, ox - 2, oy - 3), fill='#FFD08A')
    dr.ellipse(s(ox + 1, oy - r - 9, ox + 17, oy - r + 1), fill='#4CAF50', outline=CAPY_LINE, width=2 * S)
    for i, (sz, dx, dy) in enumerate([(26, 72, 34), (34, 98, 10), (44, 128, -20)]):
        dr.text(s(x + dx, y + dy), 'z' if i == 0 else 'Z', font=font(sz * S), fill=CAPY_LINE, anchor='mm',
                stroke_width=3 * S, stroke_fill='white')


def chubby_star(img, cx, cy, r):
    """Ngôi sao tròn trịa, mặt cười, có bóng sáng."""
    size = int(r * 2.4)
    def mask(rr, ox=0, oy=0):
        m = Image.new('L', (size * S, size * S), 0)
        c = size / 2
        pts = [polar(rr if i % 2 == 0 else rr * 0.56, -90 + i * 36, c + ox, c + oy + r * 0.06) for i in range(10)]
        ImageDraw.Draw(m).polygon(s(*[v for p in pts for v in p]), fill=255)
        return m.filter(ImageFilter.GaussianBlur(rr * 0.14 * S)).point(lambda v: 255 if v > 110 else 0)
    layer = Image.new('RGBA', (size * S, size * S), (0, 0, 0, 0))
    layer.paste(Image.new('RGBA', layer.size, '#EFA81C'), (0, 0), mask(r))
    layer.paste(Image.new('RGBA', layer.size, '#FBC93D'), (0, 0), mask(r * 0.93, -r * 0.03, -r * 0.05))
    d = ImageDraw.Draw(layer)
    c = size / 2
    d.ellipse(s(c - r * 0.5, c - r * 0.62, c - r * 0.34, c - r * 0.5), fill='#FFE9A8')
    for ex in (-1, 1):
        d.ellipse(s(c + ex * r * 0.2 - r * 0.07, c - r * 0.06, c + ex * r * 0.2 + r * 0.07, c + r * 0.12), fill=INK)
        d.ellipse(s(c + ex * r * 0.42 - r * 0.12, c + r * 0.14, c + ex * r * 0.42 + r * 0.12, c + r * 0.26), fill='#F59A9A')
    d.chord(s(c - r * 0.12, c + r * 0.06, c + r * 0.12, c + r * 0.3), 0, 180, fill='#7A2E22')
    d.chord(s(c - r * 0.07, c + r * 0.17, c + r * 0.07, c + r * 0.3), 0, 180, fill='#F27B8A')
    img.paste(layer, (int((cx - size / 2) * S), int((cy - size / 2) * S)), layer)


def arc_text(img, parts, acx, acy, radius, shadow):
    """Viết chữ dọc theo cung tròn tâm (acx, acy), đỉnh cung ở trên; mỗi chữ xoay theo tiếp tuyến."""
    dr = ImageDraw.Draw(img)
    glyphs = [(ch, f, c, dr.textlength(ch, font=f) / S) for text, f, c in parts for ch in text]
    total = sum(w for *_, w in glyphs)
    ang = -total / radius / 2                       # radian, 0 = đỉnh vòng tròn
    box = 320 * S
    for ch, f, color, w in glyphs:
        mid = ang + w / radius / 2
        ang += w / radius
        if ch == ' ':
            continue
        g = Image.new('RGBA', (box, box), (0, 0, 0, 0))
        d = ImageDraw.Draw(g)
        c = box // 2                                # chân chữ nằm đúng tâm ảnh, xoay quanh điểm này
        d.text((c + 3 * S, c + 7 * S), ch, font=f, fill=shadow, anchor='ms', stroke_width=12 * S, stroke_fill=shadow)
        d.text((c, c), ch, font=f, fill=color, anchor='ms', stroke_width=11 * S, stroke_fill='white')
        g = g.rotate(-math.degrees(mid), resample=Image.BICUBIC)
        px, py = acx + radius * math.sin(mid), acy - radius * math.cos(mid)
        img.paste(g, (int(px * S - c), int(py * S - c)), g)


def qr_card(img, x, y, color, size=168):
    """Thẻ trắng có mã QR tải app (logo app ở giữa, mức sửa lỗi H) và tên app."""
    q = qrcode.QRCode(error_correction=qrcode.constants.ERROR_CORRECT_H, border=0, box_size=1)
    q.add_data(STORE)
    q.make(fit=True)
    code = q.make_image(fill_color=INK, back_color='white').convert('RGB')
    code = code.resize((size * S, size * S), Image.NEAREST)
    dr = ImageDraw.Draw(img)
    pad = 12
    dr.rounded_rectangle(s(x, y, x + size + 2 * pad, y + size + 2 * pad + 36), 22 * S, fill='white')
    img.paste(code, (int((x + pad) * S), int((y + pad) * S)))
    li = int(size * 0.26)
    cx, cy = x + pad + size / 2, y + pad + size / 2
    dr.rounded_rectangle(s(cx - li / 2 - 5, cy - li / 2 - 5, cx + li / 2 + 5, cy + li / 2 + 5), 10 * S, fill='white')
    icon = Image.open(ICON).convert('RGBA').resize((li * S, li * S))
    mask = Image.new('L', icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, li * S - 1, li * S - 1], int(li * 0.23) * S, fill=255)
    img.paste(icon, (int((cx - li / 2) * S), int((cy - li / 2) * S)), mask)
    fs = 26
    while dr.textlength('Cửu Chương Vui', font=font(fs * S)) / S > size + 2 * pad - 14:
        fs -= 1
    dr.text(s(cx, y + size + 2 * pad + 14), 'Cửu Chương Vui', font=font(fs * S), fill=color, anchor='mm')


# ---------------------------------------------------------------- vẽ bảng

def render(n: int, path: str) -> str:
    ring, inner, dark, bg = PALETTE[n]
    img = Image.new('RGB', (W * S, W * S), dark)
    dr = ImageDraw.Draw(img)
    dr.rounded_rectangle(s(16, 16, W - 16, W - 16), 42 * S, fill=bg)          # khung viền màu

    # Trang trí quanh vòng tròn
    # Dấu "×" nhạt rải trên nền (màu giữa vòng ngoài và nền)
    soft = Image.blend(Image.new('RGB', (1, 1), ring), Image.new('RGB', (1, 1), bg), 0.25).getpixel((0, 0))
    for (mx, my, sz) in [(250, 60, 100), (430, 44, 70), (660, 62, 90), (155, 480, 92), (1032, 470, 80),
                         (330, 1030, 86), (750, 1034, 96), (205, 205, 60), (95, 900, 0)]:
        if sz:
            dr.text(s(mx, my), MUL, font=font(sz * S), fill=soft, anchor='mm')
    rainbow(dr, 988, 600, 60)
    heart(dr, 1012, 708, 24, PINK)
    plus(dr, 1015, 772, 16, DECOR[(n + 3) % 5])
    cloud(dr, 84, 590, 60)
    heart(dr, 62, 712, 22, DECOR[(n + 1) % 5])
    star(dr, 60, 795, 20, DECOR[(n + 2) % 5], rot=-10)
    chubby_star(img, 90, 110, 64)
    capy_sitting(img, 12, 838)
    capy_sleeping(img, 800, 84)

    # Tiêu đề uốn cong theo vòng tròn: "BẢNG NHÂN" màu đậm + số bảng màu đỏ, viền trắng dày như nhãn dán
    arc_text(img, [('BẢNG NHÂN ', font(126 * S), dark), (str(n), font(176 * S), CORAL)],
             CX - 14, TITLE_Y + TITLE_R, TITLE_R, ring)

    qr_card(img, 880, 832, dark, size=156)

    # Vòng tròn: ngoài một màu, trong nhạt hơn, vạch chia trắng (ô số 1 trên cùng, theo chiều kim đồng hồ)
    disc(dr, R_OUT + 8, fill=dark)
    disc(dr, R_OUT, fill=ring)
    disc(dr, R_MID, fill=inner)
    step = 360 / 9
    for i in range(9):
        a = -90 - step / 2 + i * step
        dr.line(s(*polar(R_IN, a), *polar(R_OUT, a)), fill='white', width=5 * S)
    disc(dr, R_MID, outline='white', width=6 * S)
    disc(dr, R_IN, fill='white', outline=ring, width=8 * S)

    # Tâm: "N×" màu đỏ
    f_c, f_x = font(126 * S), font(92 * S)
    wn = dr.textlength(str(n), font=f_c) / S
    wx = dr.textlength(MUL, font=f_x) / S
    left = CX - (wn + 2 + wx) / 2
    dr.text(s(left, CY - 4), str(n), font=f_c, fill=CORAL, anchor='lm')
    dr.text(s(left + wn + 2, CY + 6), MUL, font=f_x, fill=CORAL, anchor='lm')

    # Số trong từng ô: to, tròn; thừa số xanh đậm, kết quả màu mực, viền trắng mảnh cho nổi
    f_in, f_out = font(90 * S), font(102 * S)
    for i in range(9):
        a = -90 + i * step
        dr.text(s(*polar((R_IN + R_MID) / 2 + 4, a)), str(i + 1), font=f_in, fill=GREEN_DARK, anchor='mm')
        dr.text(s(*polar((R_MID + R_OUT) / 2 + 2, a)), str(n * (i + 1)), font=f_out, fill=INK, anchor='mm',
                stroke_width=4 * S, stroke_fill='white')


    img.resize((W, W), Image.LANCZOS).save(path, quality=92)
    return path


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in [int(a) for a in sys.argv[1:]] or range(1, 10):
        print(render(n, os.path.join(OUT, f'bang-{n}.jpg')))
