"""Đăng thử thách toán đến giờ lên fanpage (ảnh vẽ ngay trên máy chạy, tải thẳng lên Facebook).
Chạy bởi .github/workflows/challenge.yml lúc 7:30, 12:00, 17:00, 21:30 giờ Việt Nam.
  FB_PAGE_ID=... FB_PAGE_TOKEN=... python3 tools/fb/post_challenge.py [--dry-run] [--slot 0-3] [--force]
Bỏ qua nếu fanpage đã có bài "Thử thách #N:" (chạy lại không đăng trùng)."""
import os
import sys
import tempfile

import requests

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from challenge import SLOTS, START, caption, number_for, render, slot_now  # noqa: E402

GRAPH = f"https://graph.facebook.com/{os.environ.get('FB_GRAPH_VERSION', 'v23.0')}"
args = sys.argv[1:]
dry = '--dry-run' in args or os.environ.get('DRY_RUN') == 'true'
force = '--force' in args or os.environ.get('FORCE') == 'true'
page, token = os.environ.get('FB_PAGE_ID'), os.environ.get('FB_PAGE_TOKEN')

day, slot = slot_now()
override = args[args.index('--slot') + 1] if '--slot' in args else os.environ.get('SLOT') or ''
if override.strip():
    slot = int(override)
if day < START:
    if not force:
        print(f'Thử thách bắt đầu từ {START:%d/%m/%Y}, hôm nay chưa đăng.')
        sys.exit(0)
    day = START   # chạy thử trước ngày bắt đầu: xem bài của ngày đầu tiên

n = number_for(day, slot)
text = caption(n)
print(f'--- Thử thách #{n} · {day:%d/%m/%Y} buổi {SLOTS[slot]}\n{text}\n---')

if page and token:
    r = requests.get(f'{GRAPH}/{page}/published_posts', params={'fields': 'message', 'limit': 30, 'access_token': token}, timeout=60)
    r.raise_for_status()
    if any((p.get('message') or '').startswith(f'Thử thách #{n}:') for p in r.json().get('data', [])):
        print(f'Fanpage đã có Thử thách #{n}, bỏ qua.')
        sys.exit(0)
elif not dry:
    sys.exit('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.')

path = render(n, os.path.join(tempfile.gettempdir(), f'thu-thach-{n}.jpg'))
if dry:
    print(f'(Chạy thử, không đăng. Ảnh: {path})')
    sys.exit(0)

with open(path, 'rb') as f:
    r = requests.post(f'{GRAPH}/{page}/photos', data={'caption': text, 'access_token': token},
                      files={'source': (os.path.basename(path), f, 'image/jpeg')}, timeout=120)
body = r.json()
if not r.ok or 'error' in body:
    sys.exit(f"Đăng lỗi: {body.get('error', {}).get('message', r.status_code)}")
print(f"Đã đăng Thử thách #{n}: post {body.get('post_id') or body.get('id')}")
