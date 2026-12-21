// Đăng "mẹo nhớ" tiếp theo lên fanpage Facebook (ảnh + nội dung).
// Chạy tự động mỗi ngày bằng GitHub Actions (.github/workflows/fanpage.yml), hoặc chạy tay:
//   FB_PAGE_ID=... FB_PAGE_TOKEN=... node tools/fb/post_tip.mjs [--dry-run] [--force] [--id N]
//
// Không lưu trạng thái ở đâu cả: script đọc các bài đã đăng trên fanpage, tìm "Mẹo nhớ #N:" mới nhất
// rồi đăng mẹo N+1. Mỗi ngày (giờ Việt Nam) chỉ đăng một mẹo, trừ khi dùng --force.
import { readFileSync } from 'node:fs';

const root = new URL('../../', import.meta.url);
const tips = JSON.parse(readFileSync(new URL('social/tips.json', root), 'utf8'));
const SITE = 'https://hoanggia87.github.io/BangCuuChuong/';
const STORE = 'https://apps.apple.com/vn/app/id6849432709';
const GRAPH = `https://graph.facebook.com/${process.env.FB_GRAPH_VERSION || 'v23.0'}`;

const args = process.argv.slice(2);
const dryRun = args.includes('--dry-run') || process.env.DRY_RUN === 'true';
const force = args.includes('--force') || process.env.FORCE === 'true';
const idRaw = args.includes('--id') ? args[args.indexOf('--id') + 1] : process.env.TIP_ID;
const forcedId = idRaw && /^\d+$/.test(idRaw.trim()) ? Number(idRaw) : null;
const { FB_PAGE_ID: pageId, FB_PAGE_TOKEN: token } = process.env;

const vnDay = d => new Date(d).toLocaleDateString('en-CA', { timeZone: 'Asia/Ho_Chi_Minh' });
const imageUrl = id => `${SITE}social/meo-${String(id).padStart(2, '0')}.jpg`;

export function caption(tip) {
  const lines = [`Mẹo nhớ #${tip.id}: ${tip.title.replace(/\n/g, ' ')}`, ''];
  if (tip.body) lines.push(tip.body, '');
  const examples = tip.examples.filter(e => !e.left.includes('●'));
  if (examples.length) {
    lines.push(...examples.map(e => `• ${e.left}${e.right ? ` — ${e.right}` : ''}`), '');
  }
  if (tip.extra) lines.push(tip.extra, '');
  lines.push(
    'Lưu lại để ôn cùng con mỗi ngày nhé!',
    `Tải Cửu Chương Vui miễn phí cho iPhone, iPad: ${STORE}`,
    `Chơi thử trên web: ${SITE}#thu-ngay`,
    '',
    '#CửuChươngVui #BảngCửuChương #HọcToán #ToánLớp2 #ToánLớp3',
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

/** Bài mẹo mới nhất trên fanpage: { id, day } hoặc null. */
async function lastTipPost() {
  let page = await graph('GET', `/${pageId}/published_posts`, { fields: 'message,created_time', limit: '50' });
  for (let i = 0; i < 10 && page; i++) {
    for (const p of page.data ?? []) {
      const m = (p.message ?? '').match(/Mẹo nhớ #(\d+):/);
      if (m) return { id: Number(m[1]), day: vnDay(p.created_time) };
    }
    page = page.paging?.next ? await (await fetch(page.paging.next)).json() : null;
  }
  return null;
}

const configured = Boolean(pageId && token);
if (!configured && !dryRun) {
  console.log('Chưa cấu hình FB_PAGE_ID và FB_PAGE_TOKEN (GitHub Secrets) — bỏ qua, chưa đăng gì.');
  process.exit(0);
}

let nextId = forcedId;
if (nextId == null) {
  const last = configured ? await lastTipPost() : null;
  if (last && last.day === vnDay(Date.now()) && !force) {
    console.log(`Hôm nay đã đăng mẹo #${last.id}, mai đăng tiếp.`);
    process.exit(0);
  }
  nextId = (last?.id ?? 0) + 1;
}

const tip = tips.find(t => t.id === nextId);
if (!tip) {
  console.log(`Đã đăng hết ${tips.length} mẹo. Thêm mẹo mới vào social/tips.json để tiếp tục.`);
  process.exit(0);
}

const message = caption(tip);
console.log(`--- Mẹo #${tip.id} · ảnh: ${imageUrl(tip.id)}\n${message}\n---`);
if (dryRun) {
  console.log('(Chạy thử, không đăng.)');
  process.exit(0);
}

const head = await fetch(imageUrl(tip.id), { method: 'HEAD' });
if (!head.ok) throw new Error(`Ảnh chưa có trên GitHub Pages (${head.status}): ${imageUrl(tip.id)}`);

const result = await graph('POST', `/${pageId}/photos`, { url: imageUrl(tip.id), caption: message });
console.log(`Đã đăng mẹo #${tip.id}: post ${result.post_id ?? result.id}`);
