const TOKEN_KEY = 'movzi.token';
const LANG_KEY = 'movzi.lang';

export const store = {
  user: null,
  get token() { return localStorage.getItem(TOKEN_KEY) || ''; },
  set token(v) { v ? localStorage.setItem(TOKEN_KEY, v) : localStorage.removeItem(TOKEN_KEY); },
  get lang() { return localStorage.getItem(LANG_KEY) || 'ar'; },
  set lang(v) { localStorage.setItem(LANG_KEY, v); },
};

export class ApiError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

let seq = 0;
const idemKey = (path) => `web-${path.replace(/\W+/g, '-')}-${Date.now()}-${++seq}`;

export async function api(path, opts = {}) {
  const { method = 'GET', body, form, idempotencyKey, raw, token } = opts;
  const headers = {};
  // `token` lets a caller act as another account for one request, which is what the
  // split-screen simulator does: one page, three signed-in demo users.
  const bearer = token !== undefined ? token : store.token;
  if (bearer) headers.authorization = `Bearer ${bearer}`;
  let payload;
  if (form) {
    payload = form;
  } else if (body !== undefined) {
    headers['content-type'] = 'application/json';
    payload = JSON.stringify(body);
  }
  // `idempotencyKey: null` opts a POST out: the price preview writes nothing, so a stored
  // key for it would be the only row it ever created.
  if (method !== 'GET' && !form && idempotencyKey !== null) headers['idempotency-key'] = idempotencyKey || idemKey(path);

  const res = await fetch(`/api/v1${path}`, { method, headers, body: payload });
  if (raw) return res;
  let data = null;
  const text = await res.text();
  if (text) {
    try { data = JSON.parse(text); } catch { data = null; }
  }
  if (!res.ok) {
    const err = data?.error || {};
    throw new ApiError(res.status, err.code || 'error', err.message || `Request failed (${res.status})`);
  }
  return data;
}

export async function signIn(phone) {
  const out = await api('/demo/session', { method: 'POST', body: { phone } });
  store.token = out.token;
  store.user = out.user;
  return out.user;
}

export async function signOut() {
  store.token = '';
  store.user = null;
}

export async function me() {
  const res = await api('/me');
  store.user = res.user;
  return res;
}

export function demoAccounts() {
  return api('/demo/accounts');
}

/**
 * Open a demo session for a seeded phone and hand back its token without touching
 * this tab's session. The server mints it itself: no OTP ever comes back to the
 * browser, and the ops account is refused there.
 */
export async function tokenFor(phone) {
  const out = await api('/demo/session', { method: 'POST', body: { phone } });
  return { token: out.token, user: out.user };
}

/**
 * Uploaded evidence - KYC documents, proof photos, the signature - is behind the API's
 * auth, and an <img src> request carries no bearer token. So the bytes are fetched here
 * with the token and the tag is handed an object URL instead of a public path.
 */
const fileUrls = new Map();

export async function fileUrl(path, token) {
  const bearer = token !== undefined ? token : store.token;
  const key = `${bearer.slice(0, 10)}|${path}`;
  if (fileUrls.has(key)) return fileUrls.get(key);
  const res = await fetch(path, { headers: bearer ? { authorization: `Bearer ${bearer}` } : {} });
  if (!res.ok) throw new ApiError(res.status, 'file_unavailable', 'Could not load this file');
  const url = URL.createObjectURL(await res.blob());
  fileUrls.set(key, url);
  return url;
}

/** Fills in every <img data-file="..."> under `root`. */
export async function hydrateFiles(root, token) {
  const images = Array.from(root.querySelectorAll('img[data-file]'));
  await Promise.all(
    images.map(async (img) => {
      try {
        img.src = await fileUrl(img.dataset.file, token);
      } catch {
        img.classList.add('failed');
      }
    }),
  );
}
