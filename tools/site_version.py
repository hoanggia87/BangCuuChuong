"""Đồng bộ số phiên bản trên trang web (docs/) với bản đang bán trên App Store.
Chạy tự động mỗi ngày bằng .github/workflows/site-version.yml, hoặc chạy tay: python3 tools/site_version.py"""
import json, os, re, sys, urllib.request

root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
url = 'https://itunes.apple.com/lookup?id=6849432709&country=vn'
version = json.load(urllib.request.urlopen(url, timeout=30))['results'][0]['version']
if not re.fullmatch(r'\d+(\.\d+){1,2}', version):
    sys.exit(f'Phiên bản lạ từ App Store: {version!r}')

rules = {
    'docs/index.html': [(r'("softwareVersion": ")[\d.]+(")', r'\g<1>{v}\2'),
                        (r'(<dt>Phiên bản</dt><dd>)[\d.]+(</dd>)', r'\g<1>{v}\2')],
    'docs/llms.txt': [(r'(· Phiên bản )[\d.]+( ·)', r'\g<1>{v}\2')],
}
changed = []
for path, subs in rules.items():
    p = os.path.join(root, path)
    s = open(p, encoding='utf-8').read()
    new = s
    for pattern, repl in subs:
        new, n = re.subn(pattern, repl.format(v=version), new)
        if n == 0:
            sys.exit(f'Không tìm thấy chỗ ghi phiên bản trong {path}: {pattern}')
    if new != s:
        open(p, 'w', encoding='utf-8').write(new)
        changed.append(path)
print(f'App Store: {version}. ' + (f'Đã cập nhật: {", ".join(changed)}' if changed else 'Trang web đã đúng.'))
