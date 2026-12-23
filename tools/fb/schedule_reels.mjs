// Đăng video lên fanpage dưới dạng Reels. Lịch và nội dung: social/reels.json · video: social/reels/<video>.mp4
// Chạy bằng GitHub Actions (.github/workflows/reels.yml) vì mã fanpage chỉ nằm trong GitHub Secrets.
//
// Hai kiểu trong lịch:
//   "scheduled": true  → đã tải lên và hẹn giờ trên Facebook rồi, script không bao giờ đụng lại.
//   "daily": true      → mỗi ngày (cron 11:30) chạy với --today: đăng ngay video có ngày đăng là hôm nay
//                        (giờ Việt Nam), bỏ qua nếu fanpage đã có Reels cùng tiêu đề.
//   còn lại            → chạy tay (không --today): tải lên và hẹn giờ trên Facebook (chỉ được trong ~30 ngày tới).
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/schedule_reels.mjs [--today] [--dry-run] [--only v01,v03]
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
const today = args.includes('--today') || process.env.TODAY === 'true';
const { FB_PAGE_ID: pageId, FB_PAGE_TOKEN: token } = process.env;
const vnDay = d => new Date(d).toLocaleDateString('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });

const CTA = JSON.parse(readFileSync(new URL('social/cta.json', root), 'utf8'));
export const description = r =>
  [r.title, '', r.description, '', `Tải Cửu Chương Vui miễn phí cho iPhone, iPad: ${STORE}`, '',
   CTA[Number(r.video.slice(1)) % CTA.length], '', HASHTAGS].join('\n');

async function graph(path, params) {
  const res = await fetch(`${GRAPH}${path}`, { method: 'POST', body: new URLSearchParams({ ...params, access_token: token }) });
  const json = await res.json();
  if (!res.ok || json.error) throw new Error(`${path}: ${json.error?.message ?? res.status}`);
  return json;
}

if (!dryRun && !(pageId && token)) throw new Error('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.');

// --update-desc: viết lại mô tả các Reels đã hẹn giờ (chưa đăng) theo nội dung hiện tại trong lịch
if (args.includes('--update-desc') || process.env.UPDATE_DESC === 'true') {
  for (const r of plan.filter(x => x.fb_video_id && new Date(x.at) > new Date())) {
    if (dryRun) { console.log(`${r.video}: (chạy thử) ${description(r).split('\n').slice(-3, -2)}`); continue; }
    const res = await fetch(`${GRAPH}/${r.fb_video_id}`, { method: 'POST',
      body: new URLSearchParams({ description: description(r), access_token: token }) });
    const j = await res.json();
    console.log(`${r.video}: ${j.error ? 'LỖI ' + j.error.message : 'đã cập nhật mô tả'}`);
  }
  process.exit(0);
}

// --check: chỉ đọc trạng thái các video đã hẹn giờ (không tải, không đăng gì)
if (args.includes('--check') || process.env.CHECK === 'true') {
  for (const r of plan.filter(x => x.fb_video_id)) {
    const q = new URLSearchParams({ fields: 'status,published,scheduled_publish_time,permalink_url', access_token: token });
    const v = await (await fetch(`${GRAPH}/${r.fb_video_id}?${q}`)).json();
    const when = v.scheduled_publish_time ?? '-';
    console.log(`${r.video} ${r.at.slice(0, 10)}: ${v.error ? 'LỖI ' + v.error.message
      : `video=${v.status?.video_status} đăng=${v.published} hẹn=${when} ${v.published ? v.permalink_url ?? '' : ''}`}`);
  }
  process.exit(0);
}

/** Tiêu đề (dòng đầu mô tả) của các Reels đã đăng gần đây trên fanpage. */
async function postedTitles() {
  const q = new URLSearchParams({ fields: 'description', limit: '50', access_token: token });
  const json = await (await fetch(`${GRAPH}/${pageId}/video_reels?${q}`)).json();
  if (json.error) throw new Error(`video_reels: ${json.error.message}`);
  return new Set((json.data ?? []).map(v => (v.description ?? '').split('\n')[0].trim()));
}

const queue = plan.filter(r => !r.scheduled && (!only.length || only.includes(r.video)))
  .filter(r => today ? r.daily && vnDay(r.at) === vnDay(Date.now()) : !r.daily);
if (!queue.length) console.log(today ? 'Hôm nay không có Reels trong lịch.' : 'Không có video nào cần hẹn giờ.');
const posted = today && pageId && token ? await postedTitles() : new Set();
if (today && pageId && token) console.log(`Fanpage có ${posted.size} Reels gần đây.`);

let done = 0;
for (const r of queue) {
  const when = Math.floor(new Date(r.at).getTime() / 1000);
  const file = new URL(`social/reels/${r.video}.mp4`, root);
  const size = statSync(file).size;
  console.log(`--- ${r.video} · đăng lúc ${r.at} · ${(size / 1e6).toFixed(1)} MB\n${description(r)}`);
  if (today && posted.has(r.title)) { console.log('(Đã đăng rồi, bỏ qua.)'); continue; }
  if (!today && when < Date.now() / 1000 + 15 * 60) { console.log('(Giờ đăng đã qua, bỏ qua.)'); continue; }
  if (dryRun) continue;

  const { video_id: videoId } = await graph(`/${pageId}/video_reels`, { upload_phase: 'start' });
  const up = await fetch(`https://rupload.facebook.com/video-upload/${VERSION}/${videoId}`, {
    method: 'POST',
    headers: { Authorization: `OAuth ${token}`, offset: '0', file_size: String(size) },
    body: readFileSync(file),
  });
  const upJson = await up.json();
  if (!up.ok || !upJson.success) throw new Error(`Tải ${r.video} lỗi: ${upJson.debug_info?.message ?? up.status}`);
  await graph(`/${pageId}/video_reels`, today
    ? { upload_phase: 'finish', video_id: videoId, video_state: 'PUBLISHED', description: description(r) }
    : { upload_phase: 'finish', video_id: videoId, video_state: 'SCHEDULED',
        scheduled_publish_time: String(when), description: description(r) });
  console.log(`${today ? 'Đã đăng' : 'Đã hẹn giờ'} ${r.video}: video ${videoId}`);
  done++;
}
console.log(dryRun ? '(Chạy thử, chưa tải gì.)' : `Xong: ${today ? 'đăng' : 'hẹn giờ'} ${done} Reels.`);
