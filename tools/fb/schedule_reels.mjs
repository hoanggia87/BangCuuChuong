// Đăng video lên fanpage dưới dạng Reels. Lịch và nội dung: social/reels.json · video: social/reels/<video>.mp4
// Chạy bằng GitHub Actions (.github/workflows/reels.yml) vì mã fanpage chỉ nằm trong GitHub Secrets.
//
// Hai kiểu trong lịch:
//   "scheduled": true  → đã tải lên và hẹn giờ trên Facebook rồi, script không bao giờ đụng lại.
//   "daily": true      → mỗi ngày workflow chạy với --days 20: video nào có giờ đăng trong 20 ngày tới thì tải lên
//                        và hẹn giờ trên Facebook (Facebook tự đăng đúng giờ, lịch GitHub có trễ cũng không sao),
//                        bỏ qua nếu fanpage đã có Reels cùng tiêu đề (đã đăng hoặc đã hẹn giờ).
//   còn lại            → chạy tay (không --days): tải lên và hẹn giờ trên Facebook (chỉ được trong ~30 ngày tới).
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/schedule_reels.mjs [--days 20] [--dry-run] [--only v01,v03]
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
const ahead = Number((args.includes('--days') ? args[args.indexOf('--days') + 1] : process.env.DAYS) || 0);
const { FB_PAGE_ID: pageId, FB_PAGE_TOKEN: token } = process.env;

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
  for (const [edge, fields] of [['video_reels', 'description'], ['videos', 'description,published,scheduled_publish_time'],
                                 ['scheduled_posts', 'message']]) {
    const json = await (await fetch(`${GRAPH}/${pageId}/${edge}?${new URLSearchParams({ fields, limit: '100', access_token: token })}`)).json();
    if (json.error) { console.log(`${edge}: LỖI ${json.error.message}`); continue; }
    const titles = new Set((json.data ?? []).map(v => (v.description ?? v.message ?? '').split('\n')[0].trim()));
    console.log(`${edge}: ${json.data?.length} mục; lịch có trong đó: ${plan.filter(r => titles.has(r.title)).map(r => r.video).join(',')}`);
  }
  process.exit(0);
}

/** Tiêu đề (dòng đầu mô tả) của các Reels trên fanpage, cả đã đăng lẫn đã hẹn giờ. */
async function postedTitles() {
  const titles = new Set();
  let url = `${GRAPH}/${pageId}/video_reels?${new URLSearchParams({ fields: 'description', limit: '100', access_token: token })}`;
  for (let i = 0; i < 5 && url; i++) {
    const json = await (await fetch(url)).json();
    if (json.error) throw new Error(`video_reels: ${json.error.message}`);
    for (const v of json.data ?? []) titles.add((v.description ?? '').split('\n')[0].trim());
    url = json.paging?.next;
  }
  return titles;
}

const queue = plan.filter(r => !r.scheduled && (!only.length || only.includes(r.video)))
  .filter(r => ahead ? r.daily && new Date(r.at) <= Date.now() + ahead * 86400e3 : !r.daily);
if (!queue.length) console.log(ahead ? `Không có Reels nào trong ${ahead} ngày tới cần hẹn giờ.` : 'Không có video nào cần hẹn giờ.');
const posted = ahead && pageId && token ? await postedTitles() : new Set();
if (ahead && pageId && token) console.log(`Fanpage có ${posted.size} Reels (đã đăng hoặc đã hẹn giờ).`);

let done = 0;
for (const r of queue) {
  const when = Math.floor(new Date(r.at).getTime() / 1000);
  const file = new URL(`social/reels/${r.video}.mp4`, root);
  const size = statSync(file).size;
  console.log(`--- ${r.video} · đăng lúc ${r.at} · ${(size / 1e6).toFixed(1)} MB\n${description(r)}`);
  if (posted.has(r.title)) { console.log('(Đã có trên fanpage, bỏ qua.)'); continue; }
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
  await graph(`/${pageId}/video_reels`, { upload_phase: 'finish', video_id: videoId, video_state: 'SCHEDULED',
    scheduled_publish_time: String(when), description: description(r) });
  console.log(`Đã hẹn giờ ${r.video}: video ${videoId}`);
  done++;
}
console.log(dryRun ? '(Chạy thử, chưa tải gì.)' : `Xong: hẹn giờ ${done} Reels.`);
