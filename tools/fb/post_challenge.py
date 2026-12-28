"""Hẹn giờ sẵn trên Facebook các thử thách toán của những ngày tới (ảnh vẽ ngay trên máy chạy, tải thẳng lên Facebook).
Facebook tự đăng đúng 7:30, 12:00, 17:00, 21:30 giờ Việt Nam; lịch chạy của GitHub có trễ vài tiếng cũng không sao.
Chạy bởi .github/workflows/challenge.yml mỗi ngày:
  FB_PAGE_ID=... FB_PAGE_TOKEN=... python3 tools/fb/post_challenge.py [--dry-run] [--days 7]
Bài nào đã có trên fanpage (đã đăng hoặc đã hẹn giờ "Thử thách #N:") thì bỏ qua, nên chạy lại không bị trùng.
Buổi vừa qua chưa tới 2 tiếng mà chưa có bài (ví dụ lần chạy đầu tiên) thì đăng ngay."""
import os
import re
import sys
import tempfile
from datetime import datetime, timedelta

import requests

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from challenge import SLOTS, START, VN, caption, number_for, render, slot_time  # noqa: E402

GRAPH = f"https://graph.facebook.com/{os.environ.get('FB_GRAPH_VERSION', 'v23.0')}"
args = sys.argv[1:]
dry = '--dry-run' in args or os.environ.get('DRY_RUN') == 'true'
days = int(args[args.index('--days') + 1] if '--days' in args else os.environ.get('DAYS') or 7)
page, token = os.environ.get('FB_PAGE_ID'), os.environ.get('FB_PAGE_TOKEN')
if not (page and token) and not dry:
    sys.exit('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.')


def messages(edge: str, pages: int) -> list[str]:
    url, params, out = f'{GRAPH}/{page}/{edge}', {'fields': 'message', 'limit': 100, 'access_token': token}, []
    for _ in range(pages):
        r = requests.get(url, params=params, timeout=60)
        body = r.json()
        if not r.ok or 'error' in body:
            sys.exit(f"Đọc {edge} lỗi: {body.get('error', {}).get('message', r.status_code)}")
        out += [p.get('message') or '' for p in body.get('data', [])]
        url, params = body.get('paging', {}).get('next'), None
        if not url:
            break
    return out


have: set[int] = set()
if page and token:
    for m in messages('published_posts', 1) + messages('scheduled_posts', 5):
        if hit := re.match(r'Thử thách #(\d+):', m):
            have.add(int(hit[1]))
    print(f'Fanpage đã có (đăng hoặc hẹn giờ) {len(have)} thử thách gần đây.')

now = datetime.now(VN)
first, last = now + timedelta(minutes=15), now + timedelta(days=days)   # Facebook chỉ nhận hẹn giờ sau ít nhất 10 phút
todo = []   # (n, giờ đăng hoặc None = đăng ngay)
day = max(now.date() - timedelta(days=1), START)
while slot_time(day, 0) <= last:
    for slot in range(4):
        at, n = slot_time(day, slot), number_for(day, slot)
        if n in have or at > last:
            continue
        if first <= at:
            todo.append((n, at, slot))
        elif now - timedelta(hours=2) <= at:   # vừa qua giờ mà chưa có bài: đăng bù ngay
            todo.append((n, None, slot))
    day += timedelta(days=1)

if not todo:
    print(f'Đủ bài tới {last:%d/%m %H:%M}, không cần hẹn thêm.')
done = 0
for n, at, slot in todo:
    when = f'hẹn {at:%d/%m/%Y %H:%M}' if at else 'đăng ngay (bù buổi vừa qua)'
    print(f'--- Thử thách #{n} · buổi {SLOTS[slot]} · {when}')
    if dry:
        if n == todo[0][0]:
            print(caption(n))
        continue
    path = render(n, os.path.join(tempfile.gettempdir(), f'thu-thach-{n}.jpg'))
    data = {'caption': caption(n), 'access_token': token}
    if at:
        data |= {'published': 'false', 'scheduled_publish_time': str(int(at.timestamp()))}
    with open(path, 'rb') as f:
        r = requests.post(f'{GRAPH}/{page}/photos', data=data,
                          files={'source': (os.path.basename(path), f, 'image/jpeg')}, timeout=120)
    body = r.json()
    if not r.ok or 'error' in body:
        sys.exit(f"Thử thách #{n} lỗi: {body.get('error', {}).get('message', r.status_code)}")
    print(f"{'Đã hẹn giờ' if at else 'Đã đăng'}: post {body.get('post_id') or body.get('id')}")
    done += 1
print('(Chạy thử, chưa đăng gì.)' if dry else f'Xong: {done} bài.')
