"""Sinh 2 trang nội dung cho SEO/GEO từ dữ liệu có sẵn (chạy lại khi sửa social/tips.json):
  docs/bang-cuu-chuong.html              bảng cửu chương 1–9 đầy đủ + mẹo nhớ từng bảng (mẹo được kiểm bằng cách tính lại)
  docs/meo-hoc-thuoc-bang-cuu-chuong.html 30 mẹo học thuộc (từ social/tips.json, đã qua social/check_tips.py)
Chạy: python3 tools/site_pages.py"""
import html
import json
import os
from datetime import date

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SITE = 'https://hoanggia87.github.io/BangCuuChuong/'
STORE = 'https://apps.apple.com/vn/app/id6849432709'
FANPAGE = 'https://www.facebook.com/cuuchuongvui'
YOUTUBE = 'https://www.youtube.com/@cuuchuongvui'
TODAY = date.today().isoformat()
e = html.escape

# ------------------------------------------------------------ mẹo từng bảng (kiểm lại bằng phép tính)
digits = lambda n: sum(map(int, str(n)))
TABLE_TIPS = {
    1: 'Số nào nhân với 1 cũng bằng chính số đó: 1 × 7 = 7, 1 × 9 = 9.',
    2: 'Bảng 2 là đếm thêm 2: 2, 4, 6, 8, 10… Nhân 2 chính là gấp đôi, nên kết quả luôn là số chẵn.',
    3: 'Đếm thêm 3: 3, 6, 9, 12, 15… Cộng các chữ số của kết quả, bạn luôn được 3, 6 hoặc 9.',
    4: 'Nhân 4 là gấp đôi hai lần: 4 × 7 → gấp đôi 7 là 14, gấp đôi 14 là 28.',
    5: 'Kết quả luôn tận cùng bằng 0 hoặc 5: nhân số chẵn thì tận cùng 0, nhân số lẻ thì tận cùng 5.',
    6: 'Nhân 6 với một số chẵn, kết quả tận cùng bằng chính số đó: 6 × 2 = 12, 6 × 4 = 24, 6 × 6 = 36, 6 × 8 = 48.',
    7: 'Đổi chỗ các thừa số để dùng bảng đã thuộc: 7 × 6 = 6 × 7 = 42. Nhớ thêm dãy 5, 6, 7, 8: 56 = 7 × 8.',
    8: 'Nhân 8 là gấp đôi ba lần: 8 × 6 → 12 → 24 → 48.',
    9: 'Hàng chục tăng dần 0, 1, 2…, hàng đơn vị giảm dần 9, 8, 7… Cộng hai chữ số của kết quả luôn được 9.',
}
assert all(2 * m % 2 == 0 for m in range(1, 11))
assert all(digits(3 * m) % 3 == 0 and digits(digits(3 * m)) in (3, 6, 9) for m in range(1, 11))
assert all(4 * m == 2 * (2 * m) for m in range(1, 11))
assert all(5 * m % 10 == (0 if m % 2 == 0 else 5) for m in range(1, 11))
assert all(6 * m % 10 == m for m in (2, 4, 6, 8))
assert 7 * 6 == 42 and 7 * 8 == 56
assert all(8 * m == 2 * 2 * 2 * m for m in range(1, 11))
assert all(digits(9 * m) == 9 for m in range(1, 11))
assert [9 * m // 10 for m in range(1, 11)] == list(range(0, 10))
# Thuộc bảng 2, 3, 4, 5, 9 (và đổi chỗ thừa số) thì phép còn lại trong bảng 2–9 chỉ là 6 phép của 6, 7, 8
LEFT = sorted({(min(a, b), max(a, b)) for a in range(2, 10) for b in range(2, 10)} -
              {(min(a, b), max(a, b)) for a in (2, 3, 4, 5, 9) for b in range(2, 10)})
assert LEFT == [(6, 6), (6, 7), (6, 8), (7, 7), (7, 8), (8, 8)], LEFT

CSS = """
:root{--sun:#F9B442;--cream:#FFF8EC;--ink:#262B28;--soft:#5D625F;--green:#2F8F68;--title:#2B6E4E;--line:2.5px solid var(--ink)}
*{box-sizing:border-box}body{margin:0;background:var(--sun);color:var(--ink);font:17px/1.65 ui-rounded,"SF Pro Rounded",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif}
.wrap{max-width:980px;margin:0 auto;padding:22px 18px 60px}
nav{display:flex;gap:16px;flex-wrap:wrap;align-items:center;font-weight:800;margin-bottom:18px}nav a{color:var(--ink);text-decoration:none}
nav .brand{display:flex;gap:10px;align-items:center;margin-right:auto}nav img{width:36px;height:36px;border-radius:9px;border:2px solid var(--ink)}
h1{font-size:clamp(30px,5vw,46px);line-height:1.15;color:var(--title);margin:8px 0 10px;text-shadow:0 3px 0 rgba(255,255,255,.7)}
h2{font-size:25px;line-height:1.25;margin:0 0 8px}.lead{font-size:19px;max-width:760px}
.card{background:var(--cream);border:var(--line);border-radius:24px;padding:20px 22px;margin:18px 0;box-shadow:0 7px 0 rgba(38,43,40,.18)}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(270px,1fr));gap:18px}
.grid .card{margin:0}table{border-collapse:collapse;width:100%;font-size:19px;font-weight:800}
td{padding:3px 6px;border-bottom:1px dashed #d9ccb2}td:last-child{text-align:right;color:var(--green)}
.tip{font-size:15px;color:var(--soft);margin:10px 0 0}.cta{display:inline-block;background:var(--ink);color:#fff;font-weight:900;padding:12px 20px;border-radius:16px;text-decoration:none;margin:6px 8px 6px 0}
.cta.alt{background:var(--green)}ul.ex{margin:8px 0 0;padding-left:20px}ul.ex li{font-weight:700}
footer{margin-top:28px;font-size:15px}footer a{color:var(--ink);margin-right:14px}
@media print{body{background:#fff}nav,.noprint,footer{display:none}.card{box-shadow:none;break-inside:avoid}}
"""


def page(path: str, title: str, desc: str, h1: str, body: str, ld: list) -> None:
    url = SITE + path
    crumbs = {'@type': 'BreadcrumbList', 'itemListElement': [
        {'@type': 'ListItem', 'position': 1, 'name': 'Cửu Chương Vui', 'item': SITE},
        {'@type': 'ListItem', 'position': 2, 'name': h1, 'item': url}]}
    graph = json.dumps({'@context': 'https://schema.org', '@graph': ld + [crumbs]}, ensure_ascii=False, indent=1)
    doc = f"""<!doctype html>
<html lang="vi">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(title)}</title>
<meta name="description" content="{e(desc)}">
<meta name="robots" content="index, follow, max-image-preview:large">
<link rel="canonical" href="{url}">
<link rel="icon" href="icon.png"><meta name="theme-color" content="#F9B442">
<meta name="apple-itunes-app" content="app-id=6849432709">
<meta property="og:type" content="article"><meta property="og:site_name" content="Cửu Chương Vui"><meta property="og:locale" content="vi_VN">
<meta property="og:url" content="{url}"><meta property="og:title" content="{e(title)}"><meta property="og:description" content="{e(desc)}">
<meta property="og:image" content="{SITE}img/og.jpg"><meta name="twitter:card" content="summary_large_image">
<script type="application/ld+json">
{graph}
</script>
<style>{CSS}</style>
</head>
<body><div class="wrap">
<nav><a class="brand" href="./"><img src="icon.png" alt="" width="36" height="36">Cửu Chương Vui</a>
<a href="bang-cuu-chuong.html">Bảng cửu chương</a><a href="meo-hoc-thuoc-bang-cuu-chuong.html">Mẹo học thuộc</a><a href="./#thu-ngay">Chơi thử</a></nav>
<h1>{e(h1)}</h1>
{body}
<div class="card noprint"><h2>Luyện mỗi ngày với app Cửu Chương Vui</h2>
<p>App miễn phí cho iPhone, iPad: nghe đọc từng bảng, hình chấm tròn minh hoạ, luyện mỗi lần một câu (chọn, bấm số hoặc nói đáp án), thi đấu và xếp hạng. Không quảng cáo, không cần mạng.</p>
<a class="cta" href="{STORE}">Tải miễn phí trên App Store</a><a class="cta alt" href="./#thu-ngay">Chơi thử trên web</a></div>
<footer><a href="./">Trang chủ</a><a href="bang-cuu-chuong.html">Bảng cửu chương</a><a href="meo-hoc-thuoc-bang-cuu-chuong.html">Mẹo học thuộc</a><a href="support.html">Hỗ trợ</a><a href="{FANPAGE}">Facebook</a><a href="{YOUTUBE}">YouTube</a><br>Cập nhật {date.fromisoformat(TODAY):%d/%m/%Y} · © Trần Hoàng Gia</footer>
</div></body></html>
"""
    open(os.path.join(ROOT, 'docs', path), 'w', encoding='utf-8').write(doc)
    print('wrote docs/' + path)


author = {'@type': 'Person', 'name': 'Trần Hoàng Gia', 'url': SITE}

# ------------------------------------------------------------ trang 1: bảng cửu chương
cards = []
for t in range(1, 10):
    rows = ''.join(f'<tr><td>{t} × {m}</td><td>{t * m}</td></tr>' for m in range(1, 11))
    cards.append(f'<section class="card" id="bang-{t}"><h2>Bảng nhân {t}</h2><table>{rows}</table>'
                 f'<p class="tip"><b>Mẹo nhớ:</b> {e(TABLE_TIPS[t])}</p></section>')
body1 = f"""<p class="lead">Bảng cửu chương (bảng nhân) từ 1 đến 9, mỗi bảng nhân từ 1 đến 10, kèm mẹo nhớ nhanh cho từng bảng. Phù hợp học sinh lớp 2, lớp 3 đang học thuộc và lớp 4, lớp 5 muốn ôn lại. Có thể in ra giấy (Ctrl/⌘ + P).</p>
<div class="card"><h2>Học thuộc theo thứ tự nào?</h2>
<p>Nên học theo thứ tự dễ trước: <b>bảng 2, 5, 10</b> (đếm thêm), rồi <b>bảng 3, 4</b>, sau đó <b>bảng 9</b> (có quy luật cộng chữ số bằng 9), cuối cùng là <b>bảng 6, 7, 8</b>. Nhờ tính chất đổi chỗ (3 × 7 = 7 × 3), khi thuộc các bảng nhỏ thì phần lớn bảng lớn đã thuộc sẵn, chỉ còn 6 phép thật sự cần nhớ thêm: 6 × 6, 6 × 7, 6 × 8, 7 × 7, 7 × 8 và 8 × 8.</p>
<p>Xem thêm <a href="meo-hoc-thuoc-bang-cuu-chuong.html">30 mẹo học thuộc bảng cửu chương</a>.</p></div>
<div class="grid">{''.join(cards)}</div>"""
page('bang-cuu-chuong.html',
     'Bảng cửu chương 1–9 đầy đủ (bảng nhân 2 đến 9) kèm mẹo nhớ nhanh',
     'Bảng cửu chương từ 1 đến 9 đầy đủ, mỗi bảng nhân 1 đến 10, kèm mẹo nhớ từng bảng và thứ tự học dễ nhất cho học sinh lớp 2, lớp 3. In được, miễn phí.',
     'Bảng cửu chương từ 1 đến 9 (đầy đủ, kèm mẹo nhớ)', body1,
     [{'@type': 'LearningResource', '@id': SITE + 'bang-cuu-chuong.html#bang',
       'name': 'Bảng cửu chương từ 1 đến 9', 'inLanguage': 'vi', 'learningResourceType': 'Bảng tra cứu',
       'educationalLevel': 'Tiểu học (lớp 2–3)', 'teaches': 'Bảng nhân từ 1 đến 9',
       'isAccessibleForFree': True, 'dateModified': TODAY, 'author': author,
       'isPartOf': {'@id': SITE + '#website'}}])

# ------------------------------------------------------------ trang 2: 30 mẹo
tips = json.load(open(os.path.join(ROOT, 'social', 'tips.json'), encoding='utf-8'))
blocks = []
for t in tips:
    title = t['title'].replace('\n', ' ')
    ex = ''.join(f'<li>{e(x["left"])}{" — " + e(x["right"]) if x.get("right") else ""}</li>'
                 for x in t.get('examples', []) if '●' not in x['left'])
    blocks.append(f'<section class="card" id="meo-{t["id"]}"><h2>{t["id"]}. {e(title)}</h2><p>{e(t["body"])}</p>'
                  + (f'<ul class="ex">{ex}</ul>' if ex else '') + (f'<p class="tip">{e(t["extra"])}</p>' if t.get('extra') else '')
                  + '</section>')
toc = ''.join(f'<li><a href="#meo-{t["id"]}">{e(t["title"].replace(chr(10), " "))}</a></li>' for t in tips)
body2 = f"""<p class="lead">{len(tips)} mẹo giúp học sinh tiểu học học thuộc bảng cửu chương nhanh và nhớ lâu: quy luật của từng bảng, cách dùng bảng đã thuộc để suy ra bảng mới, và cách tự kiểm tra kết quả. Mọi ví dụ đều đã được kiểm tra lại bằng phép tính.</p>
<div class="card"><h2>Danh sách mẹo</h2><ol>{toc}</ol><p>Xem <a href="bang-cuu-chuong.html">bảng cửu chương 1–9 đầy đủ</a>.</p></div>
{''.join(blocks)}"""
page('meo-hoc-thuoc-bang-cuu-chuong.html',
     f'{len(tips)} mẹo học thuộc bảng cửu chương nhanh cho học sinh lớp 2, lớp 3',
     f'{len(tips)} mẹo học thuộc bảng cửu chương nhanh, nhớ lâu: quy luật bảng 9, bảng 5, bảng 6, mẹo gấp đôi, đổi chỗ thừa số và cách tự kiểm tra kết quả. Có ví dụ cụ thể.',
     f'{len(tips)} mẹo học thuộc bảng cửu chương nhanh, nhớ lâu', body2,
     [{'@type': 'Article', '@id': SITE + 'meo-hoc-thuoc-bang-cuu-chuong.html#bai',
       'headline': f'{len(tips)} mẹo học thuộc bảng cửu chương nhanh cho học sinh lớp 2, lớp 3',
       'inLanguage': 'vi', 'author': author, 'publisher': author, 'datePublished': '2026-12-23', 'dateModified': TODAY,
       'image': SITE + 'img/og.jpg', 'about': 'Bảng cửu chương', 'isPartOf': {'@id': SITE + '#website'}}])
