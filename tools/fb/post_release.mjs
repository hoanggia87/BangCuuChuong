// Thông báo phiên bản app mới lên fanpage: lấy phiên bản + "Có gì mới" từ App Store (iTunes lookup).
// Chỉ đăng khi bản đang bán ra mắt trong 3 ngày gần đây và fanpage chưa có bài "Cửu Chương Vui <phiên bản> đã có".
// Chạy mỗi sáng trong .github/workflows/site-version.yml, hoặc tay:
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/post_release.mjs [--dry-run] [--force]
import { readFileSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const CTA = JSON.parse(readFileSync(new URL('social/cta.json', root), 'utf8'));
const STORE = 'https://apps.apple.com/vn/app/id6849432709';
const GRAPH = `https://graph.facebook.com/${process.env.FB_GRAPH_VERSION || 'v23.0'}`;
const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run') || process.env.DRY_RUN === 'true';
const force = args.includes('--force') || process.env.FORCE === 'true';
const { FB_PAGE_ID: pageId, FB_PAGE_TOKEN: token } = process.env;

const app = (await (await fetch('https://itunes.apple.com/lookup?id=6849432709&country=vn')).json()).results?.[0];
if (!app) throw new Error('Không đọc được thông tin app từ App Store.');
const { version, currentVersionReleaseDate: released, releaseNotes = '' } = app;
const ageDays = (Date.now() - new Date(released).getTime()) / 864e5;
const marker = `Cửu Chương Vui ${version} đã có trên App Store`;

const message = [
  `${marker}!`,
  '',
  'Có gì mới:',
  releaseNotes.trim(),
  '',
  `Cập nhật hoặc tải miễn phí cho iPhone, iPad: ${STORE}`,
  '(Đã cài app rồi thì mở App Store → ảnh đại diện → kéo xuống để cập nhật.)',
  '',
  CTA[0],
  '',
  '#CửuChươngVui #BảngCửuChương #HọcToán',
].join('\n');
console.log(`App Store: ${version}, ra mắt ${released} (${ageDays.toFixed(1)} ngày trước)\n---\n${message}\n---`);

if (ageDays > 3 && !force) { console.log('Bản này ra mắt hơn 3 ngày rồi, không thông báo.'); process.exit(0); }
if (!pageId || !token) { if (dryRun) process.exit(0); throw new Error('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.'); }

const q = new URLSearchParams({ fields: 'message', limit: '50', access_token: token });
const posts = await (await fetch(`${GRAPH}/${pageId}/published_posts?${q}`)).json();
if (posts.error) throw new Error(posts.error.message);
if ((posts.data ?? []).some(p => (p.message ?? '').includes(marker))) { console.log('Fanpage đã thông báo bản này.'); process.exit(0); }
if (dryRun) { console.log('(Chạy thử, không đăng.)'); process.exit(0); }

const res = await fetch(`${GRAPH}/${pageId}/feed`, { method: 'POST',
  body: new URLSearchParams({ message, link: STORE, access_token: token }) });
const j = await res.json();
if (j.error) throw new Error(`Đăng lỗi: ${j.error.message}`);
console.log(`Đã đăng thông báo ${version}: ${j.id}`);
