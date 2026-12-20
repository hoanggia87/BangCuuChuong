// Điền nội dung App Store Connect cho Cửu Chương Vui qua API (chạy lại được nhiều lần).
// Chạy: node tools/asc/setup_store.mjs [--screenshots]
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { api, APP } from './lib.mjs';

const root = new URL('../../', import.meta.url).pathname;
const md = readFileSync(`${root}docs/marketing.md`, 'utf8');
const block = heading => {
  const part = md.split(`## ${heading}`)[1];
  return part.split('```')[1].replace(/^\n/, '').trimEnd();
};
const VERSION = readFileSync(`${root}project.yml`, 'utf8').match(/MARKETING_VERSION: "([\d.]+)"/)[1];
const text = {
  subtitle: 'Học bảng nhân 1–9 thật vui',
  keywords: block('Keywords'),
  promo: block('Promotional Text'),
  description: block('Description'),
  notes: block('Ghi chú cho người duyệt'),
  whatsNew: block("What's New"),
};
const site = 'https://hoanggia87.github.io/BangCuuChuong/';
const step = (s) => console.log('•', s);

// 1. Thông tin chung
await api('PATCH', `/v1/apps/${APP}`, { data: { type: 'apps', id: APP, attributes: { contentRightsDeclaration: 'DOES_NOT_USE_THIRD_PARTY_CONTENT' } } });
step('Content rights: không dùng nội dung bên thứ ba');

// Phiên bản đang soạn (tạo mới nếu bản trước đã lên store)
const editable = 'PREPARE_FOR_SUBMISSION,DEVELOPER_REJECTED,REJECTED,METADATA_REJECTED';
let ver = (await api('GET', `/v1/apps/${APP}/appStoreVersions?filter[appStoreState]=${editable}`)).data[0];
if (!ver) {
  ver = (await api('POST', '/v1/appStoreVersions', { data: { type: 'appStoreVersions', attributes: { platform: 'IOS', versionString: VERSION },
    relationships: { app: { data: { type: 'apps', id: APP } } } } })).data;
  step(`Tạo phiên bản mới ${VERSION}`);
}
// Bản thông tin chung đang bán bị khoá; sửa trên bản đi kèm phiên bản đang soạn.
const info = (await api('GET', `/v1/apps/${APP}/appInfos?include=ageRatingDeclaration`));
const infoRec = info.data.find(i => i.attributes.state !== 'READY_FOR_DISTRIBUTION') ?? info.data[0];
const infoId = infoRec.id;
await api('PATCH', `/v1/appInfos/${infoId}`, { data: { type: 'appInfos', id: infoId, relationships: {
  primaryCategory: { data: { type: 'appCategories', id: 'EDUCATION' } },
  secondaryCategory: { data: { type: 'appCategories', id: 'ENTERTAINMENT' } } } } });
step('Danh mục: Education / Entertainment');

const infoLoc = (await api('GET', `/v1/appInfos/${infoId}/appInfoLocalizations`)).data.find(l => l.attributes.locale === 'vi');
await api('PATCH', `/v1/appInfoLocalizations/${infoLoc.id}`, { data: { type: 'appInfoLocalizations', id: infoLoc.id,
  attributes: { subtitle: text.subtitle, privacyPolicyUrl: `${site}privacy.html` } } });
step(`Phụ đề + Privacy URL`);

// 2. Độ tuổi 4+ (giống Vui Học Toán)
const ageId = infoRec.relationships?.ageRatingDeclaration?.data?.id ?? info.included.find(x => x.type === 'ageRatingDeclarations').id;
const NONE = 'NONE';
await api('PATCH', `/v1/ageRatingDeclarations/${ageId}`, { data: { type: 'ageRatingDeclarations', id: ageId, attributes: {
  alcoholTobaccoOrDrugUseOrReferences: NONE, contests: NONE, gamblingSimulated: NONE, gunsOrOtherWeapons: NONE,
  horrorOrFearThemes: NONE, matureOrSuggestiveThemes: NONE, medicalOrTreatmentInformation: NONE, profanityOrCrudeHumor: NONE,
  sexualContentGraphicAndNudity: NONE, sexualContentOrNudity: NONE, violenceCartoonOrFantasy: NONE, violenceRealistic: NONE,
  violenceRealisticProlongedGraphicOrSadistic: NONE,
  gambling: false, lootBox: false, messagingAndChat: false, parentalControls: false, advertising: false,
  healthOrWellnessTopics: false, unrestrictedWebAccess: false, ageAssurance: false, userGeneratedContent: false,
  socialMedia: false } } });
step('Độ tuổi: 4+');

const isFirstRelease = (await api('GET', `/v1/apps/${APP}/appStoreVersions?filter[appStoreState]=READY_FOR_SALE`)).data.length === 0;
await api('PATCH', `/v1/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id,
  attributes: { versionString: VERSION, copyright: '2026 Tran Hoang Gia', releaseType: 'AFTER_APPROVAL' } } });
step(`Phiên bản ${VERSION}, copyright, phát hành ngay khi được duyệt`);

const vloc = (await api('GET', `/v1/appStoreVersions/${ver.id}/appStoreVersionLocalizations`)).data.find(l => l.attributes.locale === 'vi');
await api('PATCH', `/v1/appStoreVersionLocalizations/${vloc.id}`, { data: { type: 'appStoreVersionLocalizations', id: vloc.id, attributes: {
  description: text.description, keywords: text.keywords, promotionalText: text.promo,
  supportUrl: `${site}support.html`, marketingUrl: site, ...(isFirstRelease ? {} : { whatsNew: text.whatsNew }) } } });
step('Mô tả, từ khoá, promo text, Support/Marketing URL');

// 4. Thông tin cho người duyệt
const review = { contactFirstName: 'Gia', contactLastName: 'Trần Hoàng', contactPhone: '+84793737387',
  contactEmail: 'tranhoanggia1987@gmail.com', demoAccountRequired: false, notes: text.notes };
const existing = await api('GET', `/v1/appStoreVersions/${ver.id}/appStoreReviewDetail`).catch(() => null);
if (existing?.data) {
  await api('PATCH', `/v1/appStoreReviewDetails/${existing.data.id}`, { data: { type: 'appStoreReviewDetails', id: existing.data.id, attributes: review } });
} else {
  await api('POST', '/v1/appStoreReviewDetails', { data: { type: 'appStoreReviewDetails', attributes: review,
    relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: ver.id } } } } });
}
step('App Review: liên hệ + ghi chú');

// 5. Giá: miễn phí
const schedule = await api('GET', `/v1/apps/${APP}/appPriceSchedule?include=manualPrices`).catch(() => null);
if (!schedule?.included?.length) {
  const points = await api('GET', `/v1/apps/${APP}/appPricePoints?filter[territory]=USA&limit=200`);
  const free = points.data.find(p => Number(p.attributes.customerPrice) === 0);
  await api('POST', '/v1/appPriceSchedules', { data: { type: 'appPriceSchedules', relationships: {
      app: { data: { type: 'apps', id: APP } },
      baseTerritory: { data: { type: 'territories', id: 'USA' } },
      manualPrices: { data: [{ type: 'appPrices', id: '${free}' }] } } },
    included: [{ type: 'appPrices', id: '${free}', attributes: { startDate: null },
      relationships: { appPricePoint: { data: { type: 'appPricePoints', id: free.id } } } }] });
}
step('Giá: miễn phí');

// 6. Mở bán ở mọi quốc gia (giống Vui Học Toán: 175/175)
const hasAvail = await api('GET', `/v1/apps/${APP}/appAvailabilityV2`).catch(() => null);
if (!hasAvail?.data) {
  const territories = (await api('GET', '/v1/territories?limit=200')).data.map(t => t.id);
  await api('POST', '/v2/appAvailabilities', { data: { type: 'appAvailabilities', attributes: { availableInNewTerritories: true },
      relationships: { app: { data: { type: 'apps', id: APP } },
        territoryAvailabilities: { data: territories.map((t, i) => ({ type: 'territoryAvailabilities', id: `\${t${i}}` })) } } },
    included: territories.map((t, i) => ({ type: 'territoryAvailabilities', id: `\${t${i}}`, attributes: { available: true },
      relationships: { territory: { data: { type: 'territories', id: t } } } })) });
  step(`Mở bán: ${territories.length} quốc gia`);
} else step('Mở bán: đã cài trước đó');

// 7. Ảnh chụp màn hình
if (process.argv.includes('--screenshots')) {
  const sets = { APP_IPHONE_67: 'iphone-69', APP_IPAD_PRO_3GEN_129: 'ipad-13' };
  const current = await api('GET', `/v1/appStoreVersionLocalizations/${vloc.id}/appScreenshotSets?include=appScreenshots`);
  for (const [type, dir] of Object.entries(sets)) {
    let set = current.data.find(s => s.attributes.screenshotDisplayType === type);
    if (set) {
      for (const s of set.relationships.appScreenshots.data) await api('DELETE', `/v1/appScreenshots/${s.id}`);
    } else {
      set = (await api('POST', '/v1/appScreenshotSets', { data: { type: 'appScreenshotSets', attributes: { screenshotDisplayType: type },
        relationships: { appStoreVersionLocalization: { data: { type: 'appStoreVersionLocalizations', id: vloc.id } } } } })).data;
    }
    const files = readdirSync(`${root}store/screenshots/${dir}`).filter(f => f.endsWith('.png')).sort();
    for (const f of files) {
      const path = `${root}store/screenshots/${dir}/${f}`;
      const bytes = readFileSync(path);
      const shot = (await api('POST', '/v1/appScreenshots', { data: { type: 'appScreenshots',
        attributes: { fileName: f, fileSize: statSync(path).size },
        relationships: { appScreenshotSet: { data: { type: 'appScreenshotSets', id: set.id } } } } })).data;
      for (const op of shot.attributes.uploadOperations) {
        const headers = Object.fromEntries(op.requestHeaders.map(h => [h.name, h.value]));
        const res = await fetch(op.url, { method: op.method, headers, body: bytes.subarray(op.offset, op.offset + op.length) });
        if (!res.ok) throw new Error(`upload ${f}: ${res.status}`);
      }
      await api('PATCH', `/v1/appScreenshots/${shot.id}`, { data: { type: 'appScreenshots', id: shot.id,
        attributes: { uploaded: true, sourceFileChecksum: createHash('md5').update(bytes).digest('hex') } } });
    }
    step(`Ảnh ${type}: ${files.length} ảnh`);
  }
}
console.log('Xong.');
