"""Kiểm tra nội dung fanpage: mọi phép tính trong social/tips.json, cấu trúc social/features.json.
Chạy:  python3 social/check_tips.py"""
import json, os, re, sys

tips = json.load(open(__file__.replace('check_tips.py', 'tips.json')))
# Ví dụ SAI cố ý trong các mẹo "bắt lỗi" (đáp án đúng được nêu ngay sau trong cùng câu).
INTENTIONALLY_WRONG = {'9 × 7 = 62', '6 × 7 = 43'}
errors, checked = [], 0

def ev(expr):
    expr = expr.replace('×', '*').replace('−', '-').replace(':', '/')
    return eval(expr, {"__builtins__": {}})

def check(s, where):
    global checked
    # Chỉ kiểm phần là biểu thức số; bỏ qua câu chữ ("tận cùng 2", "dễ nhất"…)
    if '=' not in s or re.search(r'[^\d\s×+\-−:=().]', s) or s in INTENTIONALLY_WRONG:
        return
    parts = [p.strip() for p in s.split('=')]
    vals = [ev(p) for p in parts]
    checked += 1
    if any(v != vals[0] for v in vals):
        errors.append(f'{where}: "{s}" → {vals}')

ids = [t['id'] for t in tips]
if ids != list(range(1, len(tips) + 1)):
    errors.append(f'id phải liên tục 1..n: {ids}')
for t in tips:
    for i, e in enumerate(t['examples']):
        for side in ('left', 'right'):
            if e.get(side):
                check(e[side], f'#{t["id"]} ví dụ {i + 1} {side}')
        # "gập ngón 4 → 3 | 6" và "1 | 8": hai chữ số phải ghép thành kết quả bên trái
        m = re.search(r'(\d) \| (\d)$', e.get('right') or '')
        if m:
            checked += 1
            if int(m.group(1) + m.group(2)) != ev(e['left'].split('=')[1]):
                errors.append(f'#{t["id"]}: {e}')
        # "3 → 6 → 12": mỗi bước gấp đôi (với "× 10": thêm số 0), bước cuối bằng kết quả
        right = e.get('right') or ''
        if '→' in right and re.fullmatch(r'[\d →]+', right):
            nums = [int(x) for x in right.split('→')]
            factor = 10 if '× 10' in e['left'] else 2
            checked += 1
            if any(b != factor * a for a, b in zip(nums, nums[1:])) or nums[-1] != ev(e['left'].split('=')[1]):
                errors.append(f'#{t["id"]} chuỗi sai: {e}')
    for text in (t['body'] or '', t.get('extra') or ''):
        for m in re.finditer(r'\d+(?: [×+−] \d+)+ = \d+', text):
            check(m.group(0), f'#{t["id"]} lời')

# Kiểm các khẳng định trong tiêu đề bằng cách tính lại toàn bộ bảng
t9 = [9 * m for m in range(1, 11)]
assert all(sum(map(int, str(p))) == 9 for p in t9), 'bảng 9 tổng chữ số'
assert {sum(map(int, str(3 * m))) % 9 or 9 for m in range(1, 11)} <= {3, 6, 9}, 'bảng 3'
assert [2 * m % 10 for m in range(1, 11)] == [2, 4, 6, 8, 0] * 2
assert [4 * m % 10 for m in range(1, 11)] == [4, 8, 2, 6, 0] * 2
assert [8 * m % 10 for m in range(1, 11)] == [8, 6, 4, 2, 0] * 2
assert [6 * m % 10 for m in range(1, 11)] == [6, 2, 8, 4, 0] * 2
assert all(6 * m % 10 == m and 6 * m // 10 == m // 2 for m in (2, 4, 6, 8)), 'bảng 6 số chẵn'
assert all(5 * m % 10 == (0 if m % 2 == 0 else 5) for m in range(1, 11)), 'bảng 5'
pairs = {tuple(sorted((a, b))) for a in range(2, 10) for b in range(2, 10)}
assert len(pairs) == 36 and len([p for p in pairs if 2 not in p and 5 not in p]) == 21, '36 / 21 phép'

# Bài tính năng: id liên tục, đủ ảnh màn hình, 2–4 ý, độ dài vừa khung ảnh
here = os.path.dirname(os.path.abspath(__file__))
features = json.load(open(os.path.join(here, 'features.json')))
if [f['id'] for f in features] != list(range(1, len(features) + 1)):
    errors.append('features.json: id phải liên tục 1..n')
for f in features:
    if not 2 <= len(f['bullets']) <= 4:
        errors.append(f'Tính năng #{f["id"]}: cần 2–4 ý, đang có {len(f["bullets"])}')
    for line in f['title'].split('\n'):
        if len(line) > 22:
            errors.append(f'Tính năng #{f["id"]}: dòng tiêu đề quá dài "{line}"')
    for name in f['screens']:
        if not os.path.exists(os.path.join(here, 'screens', name + '.jpg')):
            errors.append(f'Tính năng #{f["id"]}: thiếu ảnh social/screens/{name}.jpg')

# Không dùng chữ "bé" (giữ thống nhất với App Store, xem docs/PHAT-HANH.md)
for name, data in (('tips.json', tips), ('features.json', features)):
    if re.search(r'\bbé\b', json.dumps(data, ensure_ascii=False), re.I):
        errors.append(f'{name}: có chữ "bé", hãy dùng "con" hoặc "học sinh"')

if errors:
    print('\n'.join(errors)); sys.exit(1)
print(f'OK: {len(tips)} mẹo ({checked} phép tính đều đúng, quy luật trong tiêu đề đã kiểm bằng cách tính lại bảng), {len(features)} bài tính năng hợp lệ.')
