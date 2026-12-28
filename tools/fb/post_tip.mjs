// Đăng bài tiếp theo lên fanpage Facebook (ảnh + nội dung).
// Lịch đăng: cứ 3 "Mẹo nhớ" (social/tips.json) thì xen 1 "Tính năng" (social/features.json);
// mẹo hết thì đăng nốt các tính năng còn lại.
// Chạy tự động mỗi ngày bằng GitHub Actions (.github/workflows/fanpage.yml), hoặc chạy tay:
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/post_tip.mjs --days 7 [--dry-run]
//     → hẹn giờ sẵn trên Facebook mỗi ngày một bài lúc 20:00 (giờ Việt Nam) cho 7 ngày tới. Cách workflow dùng:
//       Facebook tự đăng đúng giờ, lịch chạy của GitHub có trễ vài tiếng cũng không sao.
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/post_tip.mjs [--dry-run] [--force] [--id 12 | --id f3] [--after tip:3]
//     → đăng ngay một bài (chạy tay).
//
// Không lưu trạng thái: script đọc bài đã đăng và đã hẹn giờ trên fanpage, tìm "Mẹo nhớ #N:" hoặc "Tính năng #N:"
// mới nhất, rồi đăng (hoặc hẹn giờ) các bài đứng sau nó trong lịch. Mỗi ngày (giờ Việt Nam) chỉ một bài.
import { readFileSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const read = f => JSON.parse(readFileSync(new URL(`social/${f}`, root), 'utf8'));
const tips = read('tips.json');
const features = read('features.json');
const SITE = 'https://hoanggia87.github.io/BangCuuChuong/';
const STORE = 'https://apps.apple.com/vn/app/id6849432709';
const GRAPH = `https://graph.facebook.com/${process.env.FB_GRAPH_VERSION || 'v23.0'}`;
const HASHTAGS = '#CửuChươngVui #BảngCửuChương #HọcToán #ToánLớp2 #ToánLớp3';
const LABEL = { tip: 'Mẹo nhớ', feature: 'Tính năng' };
const CTA = JSON.parse(readFileSync(new URL('social/cta.json', root), 'utf8'));

/** Lịch đăng: [{ kind: 'tip' | 'feature', item }] */
export function buildSchedule(tipList = tips, featureList = features, tipsPerFeature = 3) {
  const out = [];
  let t = 0, f = 0;
  while (t < tipList.length || f < featureList.length) {
    for (let i = 0; i < tipsPerFeature && t < tipList.length; i++) out.push({ kind: 'tip', item: tipList[t++] });
    if (f < featureList.length) out.push({ kind: 'feature', item: featureList[f++] });
  }
  return out;
}
const schedule = buildSchedule();

const args = process.argv.slice(2);
const argValue = name => (args.includes(name) ? args[args.indexOf(name) + 1] : undefined);
const dryRun = args.includes('--dry-run') || process.env.DRY_RUN === 'true';
const force = args.includes('--force') || process.env.FORCE === 'true';
const forced = parseRef(argValue('--id') ?? process.env.TIP_ID);
const after = parseRef(argValue('--after'));   // chỉ để chạy thử: giả sử bài cuối là ...
const { FB_PAGE_ID: pageId, FB_PAGE_TOKEN: token } = process.env;

/** "12" | "tip:12" → mẹo 12;  "f3" | "feature:3" | "tn3" → tính năng 3 */
function parseRef(raw) {
  const m = raw?.trim().toLowerCase().match(/^(tip:|feature:|f|tn)?(\d+)$/);
  if (!m) return null;
  return { kind: m[1] && m[1] !== 'tip:' ? 'feature' : 'tip', id: Number(m[2]) };
}

const vnDay = d => new Date(d).toLocaleDateString('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });
const imageUrl = ({ kind, item }) =>
  `${SITE}social/${kind === 'tip' ? 'meo' : 'tinh-nang'}-${String(item.id).padStart(2, '0')}.jpg`;

export function caption({ kind, item }) {
  const lines = [`${LABEL[kind]} #${item.id}: ${item.title.replace(/\n/g, ' ')}`, ''];
  if (item.body) lines.push(item.body, '');
  if (kind === 'tip') {
    const examples = item.examples.filter(e => !e.left.includes('●'));
    if (examples.length) lines.push(...examples.map(e => `• ${e.left}${e.right ? ` — ${e.right}` : ''}`), '');
  } else {
    lines.push(...item.bullets.map(b => `• ${b}`), '');
  }
  if (item.extra) lines.push(item.extra, '');
  lines.push(
    kind === 'tip' ? 'Lưu lại để ôn cùng con mỗi ngày nhé!' : 'Thử ngay tính năng này trong app, hoàn toàn miễn phí.',
    `Tải Cửu Chương Vui cho iPhone, iPad: ${STORE}`,
    `Chơi thử trên web: ${SITE}#thu-ngay`,
    '',
    CTA[(item.id + (kind === 'tip' ? 0 : 2)) % CTA.length],
    '',
    HASHTAGS,
  );
  return lines.join('\n');
}

async function graph(method, path, params = {}) {
  const query = new URLSearchParams({ ...params, access_token: token });
  const res = method === 'GET'
    ? await fetch(`${GRAPH}${path}?${query}`)
    : await fetch(`${GRAPH}${path}`, { method, body: query });
  const json = await res.json();
  if (!res.ok || json.error) throw new Error(`${method} ${path}: ${json.error?.message ?? res.status}`);
  return json;
}

/** Bài trong lịch đăng gần nhất trên fanpage: { kind, id, day } hoặc null. */
async function lastScheduledPost() {
  let page = await graph('GET', `/${pageId}/published_posts`, { fields: 'message,created_time', limit: '50' });
  for (let i = 0; i < 10 && page; i++) {
    for (const p of page.data ?? []) {
      const m = (p.message ?? '').match(/^(Mẹo nhớ|Tính năng) #(\d+):/m);
      if (m) return { kind: m[1] === 'Mẹo nhớ' ? 'tip' : 'feature', id: Number(m[2]), day: vnDay(p.created_time) };
    }
    page = page.paging?.next ? await (await fetch(page.paging.next)).json() : null;
  }
  return null;
}

const find = ref => schedule.findIndex(e => e.kind === ref.kind && e.item.id === ref.id);

const configured = Boolean(pageId && token);
if (!configured && !dryRun) {
  console.log('Chưa cấu hình FB_PAGE_ID và FB_PAGE_TOKEN (GitHub Secrets) — bỏ qua, chưa đăng gì.');
  process.exit(0);
}

const POST_AT = '20:00';   // giờ đăng, giờ Việt Nam
const aheadDays = Number(argValue('--days') ?? process.env.DAYS ?? 0);
const refOf = message => {
  const m = (message ?? '').match(/^(Mẹo nhớ|Tính năng) #(\d+):/m);
  return m && { kind: m[1] === 'Mẹo nhớ' ? 'tip' : 'feature', id: Number(m[2]) };
};

/** Bài trong lịch đã hẹn giờ muộn nhất: { kind, id, day } hoặc null. */
async function lastPlannedPost() {
  let best = null;
  let page = await graph('GET', `/${pageId}/scheduled_posts`, { fields: 'message,scheduled_publish_time', limit: '100' });
  for (let i = 0; i < 5 && page; i++) {
    for (const p of page.data ?? []) {
      const ref = refOf(p.message);
      if (ref && (!best || p.scheduled_publish_time > best.at)) best = { ...ref, at: p.scheduled_publish_time };
    }
    page = page.paging?.next ? await (await fetch(page.paging.next)).json() : null;
  }
  const ms = t => (typeof t === 'number' ? t * 1000 : Date.parse(t));
  return best && { kind: best.kind, id: best.id, day: vnDay(ms(best.at)) };
}

if (aheadDays > 0) {
  if (!configured) throw new Error('Thiếu FB_PAGE_ID / FB_PAGE_TOKEN.');
  const last = (await lastPlannedPost()) ?? (await lastScheduledPost());
  let index = last ? find(last) + 1 : 0;
  if (last && index === 0) throw new Error(`Bài cuối (${LABEL[last.kind]} #${last.id}) không có trong lịch.`);
  console.log(last ? `Bài cuối đã có: ${LABEL[last.kind]} #${last.id} ngày ${last.day}.` : 'Fanpage chưa có bài nào trong lịch.');
  const at = day => new Date(`${day}T${POST_AT}:00+07:00`);
  const nextDay = day => vnDay(at(day).getTime() + 86400e3);
  let day = last ? nextDay(last.day) : vnDay(Date.now());
  while (at(day) < Date.now() + 15 * 60e3) day = nextDay(day);   // Facebook chỉ nhận hẹn giờ sau ít nhất 10 phút
  const until = Date.now() + aheadDays * 86400e3;
  let done = 0;
  for (; at(day) <= until && schedule[index]; day = nextDay(day), index++) {
    const entry = schedule[index];
    console.log(`--- Bài ${index + 1}/${schedule.length} · ${LABEL[entry.kind]} #${entry.item.id} · hẹn ${day} ${POST_AT}`);
    if (dryRun) continue;
    const head = await fetch(imageUrl(entry), { method: 'HEAD' });
    if (!head.ok) throw new Error(`Ảnh chưa có trên GitHub Pages (${head.status}): ${imageUrl(entry)}`);
    const result = await graph('POST', `/${pageId}/photos`, {
      url: imageUrl(entry), caption: caption(entry),
      published: 'false', scheduled_publish_time: String(Math.floor(at(day).getTime() / 1000)),
    });
    console.log(`Đã hẹn giờ: post ${result.post_id ?? result.id}`);
    done++;
  }
  if (!schedule[index]) console.log(`Đã hẹn hết ${schedule.length} bài trong lịch. Thêm mẹo hoặc tính năng mới để tiếp tục.`);
  console.log(dryRun ? '(Chạy thử, chưa hẹn giờ gì.)' : `Xong: hẹn giờ ${done} bài.`);
  process.exit(0);
}

let index;
if (forced) {
  index = find(forced);
  if (index < 0) throw new Error(`Không có ${LABEL[forced.kind]} #${forced.id} trong lịch.`);
} else {
  const last = after ? { ...after, day: '' } : configured ? await lastScheduledPost() : null;
  if (last && last.day === vnDay(Date.now()) && !force) {
    console.log(`Hôm nay đã đăng ${LABEL[last.kind]} #${last.id}, mai đăng tiếp.`);
    process.exit(0);
  }
  index = last ? find(last) + 1 : 0;
  if (last && index === 0) throw new Error(`Bài cuối (${LABEL[last.kind]} #${last.id}) không có trong lịch.`);
}

const entry = schedule[index];
if (!entry) {
  console.log(`Đã đăng hết ${schedule.length} bài trong lịch. Thêm mẹo hoặc tính năng mới để tiếp tục.`);
  process.exit(0);
}

const message = caption(entry);
console.log(`--- Bài ${index + 1}/${schedule.length} · ${LABEL[entry.kind]} #${entry.item.id} · ảnh: ${imageUrl(entry)}\n${message}\n---`);
if (dryRun) {
  console.log('(Chạy thử, không đăng.)');
  process.exit(0);
}

const head = await fetch(imageUrl(entry), { method: 'HEAD' });
if (!head.ok) throw new Error(`Ảnh chưa có trên GitHub Pages (${head.status}): ${imageUrl(entry)}`);

const result = await graph('POST', `/${pageId}/photos`, { url: imageUrl(entry), caption: message });
console.log(`Đã đăng ${LABEL[entry.kind]} #${entry.item.id}: post ${result.post_id ?? result.id}`);
