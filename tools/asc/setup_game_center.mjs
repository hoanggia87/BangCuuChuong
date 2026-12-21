// Bật Game Center và tạo 20 bảng xếp hạng trên App Store Connect (chạy lại được, không tạo trùng).
//   10 bảng "mọi thời điểm": bang1…bang9, tong   ·   10 bảng "tuần" (lặp 7 ngày từ thứ Hai 00:00 giờ VN): tuan.bang1…, tuan.tong
// Điểm = thời gian (phần trăm giây), ít hơn xếp trên. Mã phải khớp BangCuuChuong/Model/Challenge.swift (Leaderboards).
// Chạy: node tools/asc/setup_game_center.mjs
import { api, APP } from './lib.mjs';

const PREFIX = 'vn.hoanggia.bangcuuchuong';
// Apple không cho ngày bắt đầu trong quá khứ và chỉ nhận lặp theo ngày (7 ngày = PT168H).
// Thứ Hai 28/12/2026 00:00 giờ VN; cách mốc trong app (21/12) đúng 1 tuần nên ranh giới tuần vẫn khớp.
const WEEK_START = '2026-12-27T17:00:00Z';
const step = s => console.log('•', s);

const boards = [];
for (const weekly of [false, true]) {
  for (const n of [1, 2, 3, 4, 5, 6, 7, 8, 9]) {
    boards.push({ weekly, vendor: `${PREFIX}.${weekly ? 'tuan.' : ''}bang${n}`,
      reference: `${weekly ? 'Tuần - ' : ''}Bảng ${n}`, name: `Bảng ${n}${weekly ? ' – Tuần này' : ''}` });
  }
  boards.push({ weekly, vendor: `${PREFIX}.${weekly ? 'tuan.' : ''}tong`,
    reference: `${weekly ? 'Tuần - ' : ''}Tổng 9 bảng`, name: `Tổng 9 bảng${weekly ? ' – Tuần này' : ''}` });
}

// 1. Game Center cho app
let detail = await api('GET', `/v1/apps/${APP}/gameCenterDetail`).then(r => r.data).catch(() => null);
if (!detail) {
  detail = (await api('POST', '/v1/gameCenterDetails', { data: { type: 'gameCenterDetails',
    relationships: { app: { data: { type: 'apps', id: APP } } } } })).data;
  step('Bật Game Center cho app');
} else step('Game Center đã bật');

// 2. Bảng xếp hạng
const existing = new Map();
let next = `/v1/gameCenterDetails/${detail.id}/gameCenterLeaderboards?limit=200`;
while (next) {
  const page = await api('GET', next);
  for (const b of page.data) existing.set(b.attributes.vendorIdentifier, b);
  next = page.links?.next ?? null;
}

for (const b of boards) {
  let lb = existing.get(b.vendor);
  if (!lb) {
    lb = (await api('POST', '/v1/gameCenterLeaderboards', { data: { type: 'gameCenterLeaderboards',
      attributes: {
        referenceName: b.reference, vendorIdentifier: b.vendor,
        defaultFormatter: 'ELAPSED_TIME_CENTISECOND', submissionType: 'BEST_SCORE', scoreSortType: 'ASC',
        scoreRangeStart: '1', scoreRangeEnd: '360000',
        ...(b.weekly ? { recurrenceStartDate: WEEK_START, recurrenceDuration: 'PT168H', recurrenceRule: 'FREQ=DAILY;INTERVAL=7' } : {}),
      },
      relationships: { gameCenterDetail: { data: { type: 'gameCenterDetails', id: detail.id } } } } })).data;
  }
  const locs = (await api('GET', `/v1/gameCenterLeaderboards/${lb.id}/localizations`)).data;
  if (!locs.some(l => l.attributes.locale === 'vi')) {
    await api('POST', '/v1/gameCenterLeaderboardLocalizations', { data: { type: 'gameCenterLeaderboardLocalizations',
      attributes: { locale: 'vi', name: b.name },
      relationships: { gameCenterLeaderboard: { data: { type: 'gameCenterLeaderboards', id: lb.id } } } } });
  }
  step(`${existing.has(b.vendor) ? 'Đã có' : 'Tạo'}: ${b.name} (${b.vendor})`);
}
console.log('Xong.');
