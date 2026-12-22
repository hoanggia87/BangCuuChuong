// Tải video lên fanpage dưới dạng Reels hẹn giờ (Facebook tự đăng công khai đúng giờ).
// Lịch và nội dung: social/reels.json · video: social/reels/<video>.mp4
// Chạy bằng GitHub Actions (.github/workflows/reels.yml) vì mã fanpage chỉ nằm trong GitHub Secrets:
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/schedule_reels.mjs [--dry-run] [--only v01,v03]
// Bài nào đã có giờ đăng trong quá khứ (hoặc dưới 15 phút nữa) thì bỏ qua.
import { readFileSync, statSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const plan = JSON.parse(readFileSync(new URL('social/reels.json', root), 'utf8'));
const STORE = 'https://apps.apple.com/vn/app/id6849432709';
const VERSION = process.env.FB_GRAPH_VERSION || 'v23.0';
const GRAPH = `https://graph.facebook.com/${VERSION}`;
const HASHTAGS = '#CửuChươngVui #BảngCửuChương #HọcToán #ToánLớp2 #ToánLớp3 #ToánTiểuHọc';

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run') || process.env.DRY_RUN === 'true';
const onlyRaw = (args.includes('--only') ? args[args.indexOf('--only') + 1] : process.env.ONLY) || '';
const only = onlyRaw.split(',').map(s => s.trim()).filter(Boolean);
const { FB_PAGE_ID: pageId, FB_PAGE_TOKEN: token } = process.env;

export const description = r =>
  [r.title, '', r.description, '', `Tải Cửu Chương Vui miễn phí cho iPhone, iPad: ${STORE}`, '', HASHTAGS].join('\n');

async function graph(path, params) {
  const res = await fetch(`${GRAPH}${path}`, { method: 'POST', body: new URLSearchParams({ ...params, access_token: token }) });
  const json = await res.json();
  if (!res.ok || json.error) throw new Error(`${path}: ${json.error?.message ?? res.status}`);
  return json;
}

if (!dryRun && !(pageId && token)) throw new Error('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.');

let done = 0;
for (const r of plan) {
  if (only.length && !only.includes(r.video)) continue;
  const when = Math.floor(new Date(r.at).getTime() / 1000);
  const file = new URL(`social/reels/${r.video}.mp4`, root);
  const size = statSync(file).size;
  console.log(`--- ${r.video} · đăng lúc ${r.at} · ${(size / 1e6).toFixed(1)} MB\n${description(r)}`);
  if (when < Date.now() / 1000 + 15 * 60) { console.log('(Giờ đăng đã qua, bỏ qua.)'); continue; }
  if (dryRun) continue;

  const { video_id: videoId } = await graph(`/${pageId}/video_reels`, { upload_phase: 'start' });
  const up = await fetch(`https://rupload.facebook.com/video-upload/${VERSION}/${videoId}`, {
    method: 'POST',
    headers: { Authorization: `OAuth ${token}`, offset: '0', file_size: String(size) },
    body: readFileSync(file),
  });
  const upJson = await up.json();
  if (!up.ok || !upJson.success) throw new Error(`Tải ${r.video} lỗi: ${upJson.debug_info?.message ?? up.status}`);
  await graph(`/${pageId}/video_reels`, {
    upload_phase: 'finish', video_id: videoId, video_state: 'SCHEDULED',
    scheduled_publish_time: String(when), description: description(r),
  });
  console.log(`Đã hẹn giờ ${r.video}: video ${videoId}`);
  done++;
}
console.log(dryRun ? '(Chạy thử, chưa tải gì.)' : `Xong: hẹn giờ ${done} Reels.`);
