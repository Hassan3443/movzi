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
  const bearer = token || store.token;
  if (bearer) headers.authorization = `Bearer ${bearer}`;
  let payload;
  if (form) {
    payload = form;
  } else if (body !== undefined) {
    headers['content-type'] = 'application/json';
    payload = JSON.stringify(body);
  }
  if (method !== 'GET' && !form) headers['idempotency-key'] = idempotencyKey || idemKey(path);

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
  const req = await api('/auth/otp/request', { method: 'POST', body: { phone } });
  const out = await api('/auth/otp/verify', {
    method: 'POST',
    body: { requestId: req.requestId, code: req.devCode },
  });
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

/** Sign in as a demo account and hand back its token without touching this tab's session. */
export async function tokenFor(phone) {
  const req = await api('/auth/otp/request', { method: 'POST', body: { phone } });
  const out = await api('/auth/otp/verify', {
    method: 'POST',
    body: { requestId: req.requestId, code: req.devCode },
  });
  return { token: out.token, user: out.user };
}
