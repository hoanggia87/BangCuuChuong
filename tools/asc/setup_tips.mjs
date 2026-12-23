// Tạo 3 gói "Ủng hộ tác giả" (mua hàng trong ứng dụng, loại tiêu hao: mua bao nhiêu lần cũng được).
// Chạy lại được: gói nào có rồi thì chỉ cập nhật phần còn thiếu.
//   node tools/asc/setup_tips.mjs [--screenshot <png>]
import { readFileSync, statSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { api, APP } from './lib.mjs';

export const TIPS = [
  { productId: 'vn.hoanggia.bangcuuchuong.tip.small', name: 'Ủng hộ: ly trà đá', vnd: 22000,
    desc: 'Ủng hộ nhỏ để tác giả làm thêm app hay' },
  { productId: 'vn.hoanggia.bangcuuchuong.tip.medium', name: 'Ủng hộ: ly cà phê', vnd: 49000,
    desc: 'Ủng hộ để tác giả làm thêm app hay' },
  { productId: 'vn.hoanggia.bangcuuchuong.tip.large', name: 'Ủng hộ: bữa trưa', vnd: 99000,
    desc: 'Ủng hộ lớn để tác giả làm thêm app hay' },
];
const REVIEW_NOTE = 'Optional tip (consumable). It unlocks nothing: the whole app stays free. ' +
  'Home screen → "Ủng hộ tác giả" (bottom). A grown-up check (type the shown number) appears before the purchase sheet.';

const args = process.argv.slice(2);
const shot = args.includes('--screenshot') ? args[args.indexOf('--screenshot') + 1] : null;

const existing = (await api('GET', `/v1/apps/${APP}/inAppPurchasesV2?limit=50`)).data;
for (const t of TIPS) {
  let iap = existing.find(x => x.attributes.productId === t.productId);
  if (!iap) {
    iap = (await api('POST', '/v2/inAppPurchases', { data: { type: 'inAppPurchases',
      attributes: { name: t.name, productId: t.productId, inAppPurchaseType: 'CONSUMABLE', reviewNote: REVIEW_NOTE },
      relationships: { app: { data: { type: 'apps', id: APP } } } } })).data;
    console.log('Tạo', t.productId, iap.id);
  }
  const id = iap.id;

  const locs = (await api('GET', `/v2/inAppPurchases/${id}/inAppPurchaseLocalizations`)).data;
  if (!locs.some(l => l.attributes.locale === 'vi')) {
    await api('POST', '/v1/inAppPurchaseLocalizations', { data: { type: 'inAppPurchaseLocalizations',
      attributes: { locale: 'vi', name: t.name, description: t.desc },
      relationships: { inAppPurchaseV2: { data: { type: 'inAppPurchases', id } } } } });
    console.log('  + tên tiếng Việt');
  }

  // Giá: lấy bậc giá Việt Nam bằng đúng số tiền mong muốn (hoặc gần nhất)
  const sched = await api('GET', `/v2/inAppPurchases/${id}/iapPriceSchedule`).catch(() => null);
  if (!sched?.data) {
    let points = [], url = `/v2/inAppPurchases/${id}/pricePoints?filter[territory]=VNM&limit=200`;
    while (url) { const r = await api('GET', url); points.push(...r.data); url = r.links?.next; }
    const best = points.reduce((a, b) => Math.abs(+b.attributes.customerPrice - t.vnd) < Math.abs(+a.attributes.customerPrice - t.vnd) ? b : a);
    await api('POST', '/v1/inAppPurchasePriceSchedules', { data: { type: 'inAppPurchasePriceSchedules',
      relationships: { inAppPurchase: { data: { type: 'inAppPurchases', id } },
        baseTerritory: { data: { type: 'territories', id: 'VNM' } },
        manualPrices: { data: [{ type: 'inAppPurchasePrices', id: '${p}' }] } } },
      included: [{ type: 'inAppPurchasePrices', id: '${p}', attributes: { startDate: null },
        relationships: { inAppPurchasePricePoint: { data: { type: 'inAppPurchasePricePoints', id: best.id } } } }] });
    console.log(`  + giá ${best.attributes.customerPrice} đ`);
  }

  const avail = await api('GET', `/v2/inAppPurchases/${id}/inAppPurchaseAvailability`).catch(() => null);
  if (!avail?.data) {
    let terr = [], url = '/v1/territories?limit=200';
    while (url) { const r = await api('GET', url); terr.push(...r.data); url = r.links?.next; }
    await api('POST', '/v1/inAppPurchaseAvailabilities', { data: { type: 'inAppPurchaseAvailabilities',
      attributes: { availableInNewTerritories: true },
      relationships: { inAppPurchase: { data: { type: 'inAppPurchases', id } },
        availableTerritories: { data: terr.map(x => ({ type: 'territories', id: x.id })) } } } });
    console.log(`  + bán ở ${terr.length} quốc gia/vùng`);
  }

  if (shot) {
    const cur = await api('GET', `/v2/inAppPurchases/${id}/appStoreReviewScreenshot`).catch(() => null);
    if (cur?.data) await api('DELETE', `/v1/inAppPurchaseAppStoreReviewScreenshots/${cur.data.id}`);
    const bytes = readFileSync(shot);
    const res = (await api('POST', '/v1/inAppPurchaseAppStoreReviewScreenshots', { data: { type: 'inAppPurchaseAppStoreReviewScreenshots',
      attributes: { fileName: 'tip.png', fileSize: statSync(shot).size },
      relationships: { inAppPurchaseV2: { data: { type: 'inAppPurchases', id } } } } })).data;
    for (const op of res.attributes.uploadOperations) {
      const r = await fetch(op.url, { method: op.method, headers: Object.fromEntries(op.requestHeaders.map(h => [h.name, h.value])),
        body: bytes.subarray(op.offset, op.offset + op.length) });
      if (!r.ok) throw new Error(`Tải ảnh lỗi ${r.status}`);
    }
    await api('PATCH', `/v1/inAppPurchaseAppStoreReviewScreenshots/${res.id}`, { data: { type: 'inAppPurchaseAppStoreReviewScreenshots',
      id: res.id, attributes: { uploaded: true, sourceFileChecksum: createHash('md5').update(bytes).digest('hex') } } });
    console.log('  + ảnh cho người duyệt');
  }
  const state = (await api('GET', `/v2/inAppPurchases/${id}`)).data.attributes.state;
  console.log(`  ${t.productId}: ${state}`);
}
