"""Báo Bing (và các công cụ dùng IndexNow) các trang trong docs/sitemap.xml vừa thay đổi.
Khoá xác minh là file docs/<khoá>.txt (32 ký tự hex). Chạy: python3 tools/indexnow.py"""
import glob, json, os, re, sys, urllib.request

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs')
keys = [os.path.basename(p)[:-4] for p in glob.glob(os.path.join(root, '*.txt')) if re.fullmatch(r'[0-9a-f]{32}\.txt', os.path.basename(p))]
if not keys:
    sys.exit('Không thấy file khoá IndexNow trong docs/.')
key = keys[0]
base = 'https://hoanggia87.github.io/BangCuuChuong/'
urls = re.findall(r'<loc>(.*?)</loc>', open(os.path.join(root, 'sitemap.xml'), encoding='utf-8').read())
body = json.dumps({'host': 'hoanggia87.github.io', 'key': key, 'keyLocation': f'{base}{key}.txt', 'urlList': urls}).encode()
req = urllib.request.Request('https://api.indexnow.org/indexnow', data=body,
                             headers={'Content-Type': 'application/json; charset=utf-8'})
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        print(f'IndexNow: {r.status} cho {len(urls)} trang')   # 200/202 = đã nhận
except urllib.error.HTTPError as e:
    sys.exit(f'IndexNow lỗi {e.code}: {e.read().decode()[:300]}')
