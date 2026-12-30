"""Đăng một bài nhiều ảnh lên fanpage (ảnh đầu tiên là ảnh bìa, Facebook tự xếp lưới).
Nội dung bài: social/do-con/bai-N.json  {"images": [...tệp trong cùng thư mục], "message": "..."}
  FB_PAGE_ID=... FB_PAGE_TOKEN=... python3 tools/fb/post_album.py social/do-con/bai-1.json [--at 2026-12-30T20:30] [--dry-run]
Không có --at: đăng ngay. Có --at (giờ Việt Nam): hẹn giờ trên Facebook.
Chạy bằng .github/workflows/album.yml vì mã fanpage chỉ nằm trong GitHub Secrets."""
import json
import os
import sys
from datetime import datetime, timedelta, timezone

import requests

GRAPH = f"https://graph.facebook.com/{os.environ.get('FB_GRAPH_VERSION', 'v23.0')}"
args = sys.argv[1:]
dry = '--dry-run' in args or os.environ.get('DRY_RUN') == 'true'
at_raw = (args[args.index('--at') + 1] if '--at' in args else os.environ.get('AT') or '').strip()
check_id = os.environ.get('CHECK_ID', '').strip()
if check_id:   # chỉ xem trạng thái một bài: đã công khai chưa, link
    r = requests.get(f'{GRAPH}/{check_id}', params={'fields': 'is_published,created_time,permalink_url,status_type',
                                                   'access_token': os.environ['FB_PAGE_TOKEN']}, timeout=60)
    print(r.json())
    sys.exit(0)
spec_path = next(a for a in args if a.endswith('.json'))
page, token = os.environ.get('FB_PAGE_ID'), os.environ.get('FB_PAGE_TOKEN')

spec = json.load(open(spec_path, encoding='utf-8'))
folder = os.path.dirname(spec_path)
files = [os.path.join(folder, f) for f in spec['images']]
missing = [f for f in files if not os.path.exists(f)]
if missing:
    sys.exit(f'Thiếu ảnh: {missing}')
at = None
if at_raw:
    at = datetime.fromisoformat(at_raw).replace(tzinfo=timezone(timedelta(hours=7)))
    if at < datetime.now(timezone.utc) + timedelta(minutes=15):
        sys.exit(f'Giờ hẹn {at_raw} phải sau bây giờ ít nhất 15 phút.')
print(f"--- {len(files)} ảnh: {', '.join(spec['images'])} · {'hẹn ' + at_raw if at else 'đăng ngay'}\n{spec['message']}\n---")
if dry:
    print('(Chạy thử, chưa đăng gì.)')
    sys.exit(0)
if not (page and token):
    sys.exit('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.')


def check(r, what):
    body = r.json()
    if not r.ok or 'error' in body:
        sys.exit(f"{what} lỗi: {body.get('error', {}).get('message', r.status_code)}")
    return body


ids = []
for f in files:   # tải từng ảnh lên ở dạng chưa đăng, lấy id để gắn vào bài
    data = {'published': 'false', 'access_token': token}
    if at:
        data['temporary'] = 'true'
    with open(f, 'rb') as fh:
        ids.append(check(requests.post(f'{GRAPH}/{page}/photos', data=data,
                                       files={'source': (os.path.basename(f), fh, 'image/jpeg')}, timeout=120),
                         f'Tải {f}')['id'])
data = {'message': spec['message'], 'access_token': token}
data |= {f'attached_media[{i}]': json.dumps({'media_fbid': x}) for i, x in enumerate(ids)}
if at:
    data |= {'published': 'false', 'scheduled_publish_time': str(int(at.timestamp()))}
post = check(requests.post(f'{GRAPH}/{page}/feed', data=data, timeout=120), 'Đăng bài')
print(f"{'Đã hẹn giờ' if at else 'Đã đăng'}: post {post['id']} · https://www.facebook.com/{post['id']}")
