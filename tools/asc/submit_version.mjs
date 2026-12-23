// Nộp phiên bản đang soạn cho Apple duyệt: chờ build xử lý xong, gắn build, bật Game Center cho phiên bản,
// đưa phiên bản app + các bảng xếp hạng và gói mua hàng trong ứng dụng chưa duyệt vào hồ sơ, rồi nộp.
// Chạy: node tools/asc/submit_version.mjs <build number>      ví dụ: node tools/asc/submit_version.mjs 202612221132
import { api, APP } from './lib.mjs';

const buildNumber = process.argv[2];
if (!buildNumber) throw new Error('Thiếu số build (xem git tag build-…)');
const step = s => console.log('•', s);
const sleep = ms => new Promise(r => setTimeout(r, ms));

const ver = (await api('GET', `/v1/apps/${APP}/appStoreVersions?filter[appStoreState]=PREPARE_FOR_SUBMISSION,DEVELOPER_REJECTED,REJECTED,METADATA_REJECTED`)).data[0];
if (!ver) throw new Error('Không có phiên bản nào đang soạn — chạy node tools/asc/setup_store.mjs trước.');
step(`Phiên bản ${ver.attributes.versionString}`);

// 1. Build
let build;
for (let i = 0; i < 40; i++) {
  build = (await api('GET', `/v1/builds?filter[app]=${APP}&filter[version]=${buildNumber}`)).data[0];
  const state = build?.attributes.processingState ?? 'CHƯA HIỆN';
  if (state === 'VALID') break;
  if (state === 'FAILED' || state === 'INVALID') throw new Error(`Build ${buildNumber}: ${state}`);
  console.log(`  chờ build ${buildNumber}: ${state}`);
  await sleep(30000);
}
if (build?.attributes.processingState !== 'VALID') throw new Error('Build chưa xử lý xong, thử lại sau.');
await api('PATCH', `/v1/appStoreVersions/${ver.id}/relationships/build`, { data: { type: 'builds', id: build.id } });
step(`Gắn build ${buildNumber}`);

// 2. Game Center cho phiên bản này
const detail = await api('GET', `/v1/apps/${APP}/gameCenterDetail`).then(r => r.data).catch(() => null);
const leaderboardVersions = [];
if (detail) {
  const gcv = await api('GET', `/v1/appStoreVersions/${ver.id}/gameCenterAppVersion`).then(r => r.data).catch(() => null);
  if (!gcv) {
    await api('POST', '/v1/gameCenterAppVersions', { data: { type: 'gameCenterAppVersions',
      relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: ver.id } } } } });
    step('Bật Game Center cho phiên bản');
  }
  let next = `/v1/gameCenterDetails/${detail.id}/gameCenterLeaderboardsV2?limit=200`;
  while (next) {
    const page = await api('GET', next);
    for (const lb of page.data) {
      const versions = await api('GET', lb.relationships.versions.links.related.replace('https://api.appstoreconnect.apple.com', ''));
      for (const v of versions.data) if (v.attributes.state === 'PREPARE_FOR_SUBMISSION') leaderboardVersions.push(v);
    }
    next = page.links?.next ?? null;
  }
  step(`Bảng xếp hạng chờ duyệt: ${leaderboardVersions.length}`);
}

// 3. Hồ sơ nộp
const open = (await api('GET', `/v1/reviewSubmissions?filter[app]=${APP}&filter[state]=READY_FOR_REVIEW,UNRESOLVED_ISSUES`)).data[0];
const sub = open ?? (await api('POST', '/v1/reviewSubmissions', { data: { type: 'reviewSubmissions', attributes: { platform: 'IOS' },
  relationships: { app: { data: { type: 'apps', id: APP } } } } })).data;
const addItem = async (relationship, type, id) => {
  try {
    await api('POST', '/v1/reviewSubmissionItems', { data: { type: 'reviewSubmissionItems', relationships: {
      reviewSubmission: { data: { type: 'reviewSubmissions', id: sub.id } }, [relationship]: { data: { type, id } } } } });
    return true;
  } catch (e) {
    if (/already/i.test(e.message)) return true;
    console.log(`  ✗ ${type} ${id}: ${e.message.slice(0, 300)}`);
    return false;
  }
};
await addItem('appStoreVersion', 'appStoreVersions', ver.id);
let added = 0;
for (const v of leaderboardVersions) if (await addItem('gameCenterLeaderboardVersion', 'gameCenterLeaderboardVersions', v.id)) added++;
step(`Hồ sơ: phiên bản app + ${added}/${leaderboardVersions.length} bảng xếp hạng`);

// 3b. Gói mua hàng trong ứng dụng (ủng hộ tác giả) chưa duyệt: nộp kèm phiên bản này
const iaps = (await api('GET', `/v1/apps/${APP}/inAppPurchasesV2?limit=50`)).data.filter(x => x.attributes.state === 'READY_TO_SUBMIT');
for (const x of iaps) {
  try {
    await api('POST', '/v1/inAppPurchaseSubmissions', { data: { type: 'inAppPurchaseSubmissions',
      relationships: { inAppPurchaseV2: { data: { type: 'inAppPurchases', id: x.id } } } } });
  } catch (e) {
    if (!/FIRST_CONSUMABLE_MUST_BE_SUBMITTED_ON_VERSION|has no pending version for submission/.test(String(e.message))) throw e;
    // API không gắn được gói đầu tiên: phải chọn trên web, rồi nộp ở đó
    console.log(`Chưa nộp. Gói mua hàng đầu tiên của app phải chọn trên web: App Store Connect → phiên bản ${ver.attributes.versionString}` +
      ' → mục "Mua hàng trong ứng dụng và gói đăng ký" → chọn các gói → Lưu → "Thêm để xem xét" / "Gửi để xem xét".');
    process.exit(1);
  }
}
step(`Gói mua hàng trong ứng dụng nộp kèm: ${iaps.length}`);

// 4. Nộp
const done = await api('PATCH', `/v1/reviewSubmissions/${sub.id}`, { data: { type: 'reviewSubmissions', id: sub.id, attributes: { submitted: true } } });
step(`Đã nộp: ${done.data.attributes.state}`);
