import { readFileSync } from "node:fs";
import { createSign } from 'node:crypto';
import { homedir } from 'node:os';
const env = Object.fromEntries(readFileSync(`${homedir()}/.appstoreconnect/asc.env`, 'utf8').trim().split('\n').map(l => l.split('=')));
const key = readFileSync(`${homedir()}/.appstoreconnect/private_keys/AuthKey_${env.ASC_KEY_ID}.p8`, 'utf8');
function token() {
  const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
  const now = Math.floor(Date.now() / 1000);
  const h = b64({ alg: 'ES256', kid: env.ASC_KEY_ID, typ: 'JWT' });
  const b = b64({ iss: env.ASC_ISSUER_ID, iat: now, exp: now + 1100, aud: 'appstoreconnect-v1' });
  const s = createSign('SHA256').update(`${h}.${b}`).sign({ key, dsaEncoding: 'ieee-p1363' }).toString('base64url');
  return `${h}.${b}.${s}`;
}
export async function api(method, path, body) {
  const res = await fetch(path.startsWith('http') ? path : `https://api.appstoreconnect.apple.com${path}`, {
    method, headers: { Authorization: `Bearer ${token()}`, 'Content-Type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined });
  const text = await res.text();
  const json = text ? JSON.parse(text) : {};
  if (!res.ok) throw new Error(`${method} ${path} → ${res.status}: ${JSON.stringify(json.errors?.map(e => [e.detail || e.title, e.meta?.associatedErrors].filter(Boolean)))}`);
  return json;
}
export const APP = '6849432709';
