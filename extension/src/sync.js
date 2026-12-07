import { normalizeDomainList } from './domains.js';
import { normalizeMode } from './defaults.js';
import { defaultSyncState, normalizeDeepFocus } from './state.js';

/** @typedef {import('./state.js').AppState} AppState */
/** @typedef {import('./state.js').Session} Session */
/** @typedef {import('./state.js').SyncState} SyncState */
/** @typedef {ReturnType<typeof import('./state.js').createStore>} Store */

/**
 * @typedef {object} SyncDeps
 * @property {typeof fetch} fetch
 * @property {() => number} [now]
 * @property {() => number} [random]
 * @property {number} [waitSeconds] Long-poll duration for focus state.
 * @property {number} [timeoutMs]
 */

export const SYNC_DEFAULTS = Object.freeze({
  waitSeconds: 25,
  timeoutMs: 40_000,
  backoffBaseMs: 30_000,
  backoffMaxMs: 15 * 60_000,
});

export const DISABLED_MESSAGE = 'Sync server coming soon';
const PLATFORM = 'chromium-extension';

/** @typedef {'offline' | 'unauthorized' | 'rate_limited' | 'conflict' | 'rejected' | 'server' | 'invalid_response'} SyncErrorKind */

export class SyncError extends Error {
  /**
   * @param {SyncErrorKind} kind
   * @param {string} message
   * @param {{ status?: number, code?: string, retryAfterMs?: number }} [details]
   */
  constructor(kind, message, details = {}) {
    super(message);
    this.name = 'SyncError';
    this.kind = kind;
    this.status = details.status;
    this.code = details.code;
    this.retryAfterMs = details.retryAfterMs;
  }
}

/**
 * Validates a server URL. HTTPS is required except for loopback development servers.
 * @param {unknown} input
 * @returns {string | null}
 */
export function normalizeServerUrl(input) {
  if (typeof input !== 'string' || !input.trim()) return null;
  let url;
  try {
    url = new URL(input.trim());
  } catch {
    return null;
  }
  const loopback = ['localhost', '127.0.0.1', '[::1]'].includes(url.hostname);
  if (url.protocol !== 'https:' && !(loopback && url.protocol === 'http:')) return null;
  if (url.username || url.password) return null;
  return `${url.origin}${url.pathname}`.replace(/\/+$/, '');
}

/** Pairing codes are 8 Crockford base32 characters, shown as `ABCD-EFGH`. */
export function normalizePairingCode(input) {
  const code = String(input ?? '').toUpperCase().replace(/[\s-]/g, '');
  return /^[0-9A-HJKMNP-TV-Z]{8}$/.test(code) ? code : null;
}

/**
 * Exponential backoff with ±20% jitter, never shorter than a server's Retry-After.
 * @param {number} failures Consecutive failures, starting at 1.
 * @param {number} [retryAfterMs]
 * @param {() => number} [random]
 */
export function backoffDelay(failures, retryAfterMs = 0, random = Math.random) {
  const exponential = Math.min(SYNC_DEFAULTS.backoffBaseMs * 2 ** Math.max(0, failures - 1), SYNC_DEFAULTS.backoffMaxMs);
  const jittered = Math.round(exponential * (0.8 + 0.4 * random()));
  return Math.max(jittered, retryAfterMs);
}

/**
 * A thin client for the Finis sync API (`sync/openapi.yaml`).
 * @param {{ fetch: typeof fetch, baseUrl: string, token?: string | null, timeoutMs?: number }} options
 */
export function createApi({ fetch, baseUrl, token = null, timeoutMs = SYNC_DEFAULTS.timeoutMs }) {
  /**
   * @param {string} method @param {string} path
   * @param {{ body?: unknown, etag?: string | null, match?: 'If-None-Match' | 'If-Match' }} [options]
   * @returns {Promise<{ status: number, etag: string | null, data: any }>}
   */
  async function request(method, path, { body, etag, match } = {}) {
    /** @type {Record<string, string>} */
    const headers = { Accept: 'application/json' };
    if (token) headers.Authorization = `Bearer ${token}`;
    if (body !== undefined) headers['Content-Type'] = 'application/json';
    if (etag && match) headers[match] = etag;

    let response;
    try {
      response = await fetch(`${baseUrl}${path}`, {
        method,
        headers,
        body: body === undefined ? undefined : JSON.stringify(body),
        signal: AbortSignal.timeout(timeoutMs),
        cache: 'no-store',
      });
    } catch {
      throw new SyncError('offline', 'Can’t reach the sync server');
    }

    const responseEtag = response.headers.get('ETag');
    if (response.status === 304) return { status: 304, etag: responseEtag ?? etag ?? null, data: null };
    if (!response.ok) throw await errorFrom(response);

    if (response.status === 204) return { status: 204, etag: responseEtag, data: null };
    try {
      return { status: response.status, etag: responseEtag, data: await response.json() };
    } catch {
      throw new SyncError('invalid_response', 'Unexpected response from the sync server', { status: response.status });
    }
  }

  return {
    /** @param {string} code @param {{ name: string, clientVersion: string }} device */
    redeem: (code, device) => request('POST', '/v1/devices/redeem', { body: { code, device: { ...device, platform: PLATFORM } } }),
    /** @param {{ etag?: string | null, waitSeconds?: number }} options */
    getFocusState: ({ etag, waitSeconds = 0 }) =>
      request('GET', `/v1/focus/state${waitSeconds > 0 && etag ? `?wait=${waitSeconds}` : ''}`, { etag, match: 'If-None-Match' }),
    /** @param {{ etag?: string | null }} options */
    getWebsites: ({ etag }) => request('GET', '/v1/deep-focus/websites', { etag, match: 'If-None-Match' }),
    /** @param {import('./state.js').DeepFocus} websites @param {{ etag?: string | null }} options */
    putWebsites: (websites, { etag }) => request('PUT', '/v1/deep-focus/websites', { body: websites, etag, match: 'If-Match' }),
  };
}

/** @param {Response} response */
async function errorFrom(response) {
  /** @type {any} */
  let problem = {};
  try {
    problem = await response.json();
  } catch {}
  const status = response.status;
  const details = { status, code: typeof problem.code === 'string' ? problem.code : undefined };
  if (status === 401) return new SyncError('unauthorized', 'Pairing expired. Pair again from the Finis app.', details);
  if (status === 412) return new SyncError('conflict', 'Lists changed on the server', details);
  if (status === 429) {
    const retryAfterMs = Math.max(0, Number(response.headers.get('Retry-After')) || 0) * 1000;
    return new SyncError('rate_limited', 'Sync is rate limited. Retrying soon.', { ...details, retryAfterMs });
  }
  if (status >= 500) return new SyncError('server', `Sync server error (${status})`, details);
  return new SyncError('rejected', typeof problem.detail === 'string' ? problem.detail : `Request failed (${status})`, details);
}

/**
 * Decides whether a sync cycle should run. Returns the sync state to store
 * when it should not, or null to proceed.
 * @param {AppState} state @param {number} now
 * @returns {{ sync: SyncState, skip: boolean } | null}
 */
export function syncGate({ settings, sync }, now) {
  if (!settings.serverUrl) {
    return { sync: { ...defaultSyncState(), status: 'disabled', message: DISABLED_MESSAGE }, skip: true };
  }
  if (!settings.deviceToken) {
    const message = sync.status === 'unpaired' && sync.message ? sync.message : 'Not paired';
    return { sync: { ...defaultSyncState(), status: 'unpaired', message }, skip: true };
  }
  if (sync.nextAttemptAt > now) return { sync, skip: true };
  return null;
}

/**
 * Runs one sync cycle: pushes or pulls the website lists, then long-polls
 * the focus state. Every write re-reads storage so local edits made while a
 * request is in flight are never lost.
 * @param {Store} store
 * @param {SyncDeps} deps
 * @returns {Promise<SyncState>}
 */
export async function runSyncCycle(store, deps) {
  const now = deps.now ?? Date.now;
  const state = await store.read();
  const gate = syncGate(state, now());
  if (gate) {
    if (JSON.stringify(gate.sync) !== JSON.stringify(state.sync)) await store.write({ sync: gate.sync });
    return gate.sync;
  }

  const api = createApi({ fetch: deps.fetch, baseUrl: state.settings.serverUrl, token: state.settings.deviceToken, timeoutMs: deps.timeoutMs });
  try {
    const websites = await syncWebsites(api, state);
    const afterWebsites = await store.update((current) => applyWebsites(current, state.settings.listsRevision, websites));

    const focus = await api.getFocusState({
      etag: afterWebsites.sync.focusEtag,
      waitSeconds: deps.waitSeconds ?? SYNC_DEFAULTS.waitSeconds,
    });
    const final = await store.update((current) => ({
      session: focus.status === 304 ? undefined : reconcileSession(current.session, focus.data, now()),
      sync: {
        ...current.sync,
        status: 'connected',
        message: 'Synced',
        lastSyncAt: now(),
        failures: 0,
        nextAttemptAt: 0,
        focusEtag: focus.etag,
      },
    }));
    return final.sync;
  } catch (error) {
    const final = await store.update((current) => applyFailure(current, error, now(), deps.random));
    return final.sync;
  }
}

/**
 * @typedef {{ kind: 'unchanged' } | { kind: 'pushed', etag: string | null } | { kind: 'remote', etag: string | null, data: any }} WebsitesResult
 */

/** @param {ReturnType<typeof createApi>} api @param {AppState} state @returns {Promise<WebsitesResult>} */
async function syncWebsites(api, { settings, sync }) {
  if (settings.listsRevision !== sync.pushedRevision) {
    const { mode, blockedDomains, allowedDomains } = settings;
    try {
      const pushed = await api.putWebsites({ mode, blockedDomains, allowedDomains }, { etag: sync.websitesEtag });
      return { kind: 'pushed', etag: pushed.etag };
    } catch (error) {
      if (!(error instanceof SyncError) || error.kind !== 'conflict') throw error;
    }
  }
  const pulled = await api.getWebsites({ etag: sync.websitesEtag });
  return pulled.status === 304 ? { kind: 'unchanged' } : { kind: 'remote', etag: pulled.etag, data: pulled.data };
}

/**
 * @param {AppState} current @param {number} baseRevision @param {WebsitesResult} result
 * @returns {Partial<AppState>}
 */
function applyWebsites(current, baseRevision, result) {
  if (result.kind === 'unchanged') return {};
  if (result.kind === 'pushed') {
    return { sync: { ...current.sync, websitesEtag: result.etag, pushedRevision: baseRevision } };
  }
  if (current.settings.listsRevision !== baseRevision) {
    return { sync: { ...current.sync, websitesEtag: result.etag } };
  }
  const data = result.data ?? {};
  const settings = {
    ...current.settings,
    mode: normalizeMode(data.mode),
    blockedDomains: normalizeDomainList(data.blockedDomains),
    allowedDomains: normalizeDomainList(data.allowedDomains),
  };
  return { settings, sync: { ...current.sync, websitesEtag: result.etag, pushedRevision: settings.listsRevision } };
}

/**
 * Merges the server's focus state into the local session. A server session
 * replaces any manual one; when the server reports no session, only a
 * server-started session is ended.
 * @param {Session | null} session @param {any} remote @param {number} now
 * @returns {Session | null}
 */
export function reconcileSession(session, remote, now) {
  const endsAt = Date.parse(remote?.endsAt);
  const remoteActive = remote?.active === true && typeof remote.sessionId === 'string' && endsAt > now;
  if (!remoteActive) return session?.source === 'server' ? null : session;

  const startedAt = Date.parse(remote.startedAt);
  /** @type {Session} */
  const next = {
    sessionId: remote.sessionId,
    source: 'server',
    startedAt: Number.isFinite(startedAt) ? startedAt : now,
    endsAt,
  };
  const deepFocus = normalizeDeepFocus(remote.deepFocus);
  const merged = deepFocus ? { ...next, deepFocus } : next;
  return JSON.stringify(merged) === JSON.stringify(session) ? session : merged;
}

/** @param {AppState} current @param {unknown} error @param {number} now @param {() => number} [random] */
function applyFailure(current, error, now, random) {
  const failure = error instanceof SyncError ? error : new SyncError('invalid_response', 'Unexpected response from the sync server');
  if (failure.kind === 'unauthorized') {
    return {
      settings: { ...current.settings, deviceToken: null, deviceId: null },
      sync: { ...defaultSyncState(), status: /** @type {const} */ ('unpaired'), message: failure.message },
    };
  }
  const failures = current.sync.failures + 1;
  return {
    sync: {
      ...current.sync,
      status: failure.kind === 'offline' ? /** @type {const} */ ('offline') : /** @type {const} */ ('error'),
      message: failure.message,
      failures,
      nextAttemptAt: now + backoffDelay(failures, failure.retryAfterMs, random),
    },
  };
}

/**
 * Redeems a pairing code shown by the Finis app and stores the device token.
 * @param {Store} store
 * @param {{ serverUrl: string, code: string, deviceName: string, clientVersion: string }} input
 * @param {SyncDeps} deps
 * @returns {Promise<{ ok: true } | { ok: false, message: string }>}
 */
export async function pairDevice(store, input, deps) {
  const serverUrl = normalizeServerUrl(input.serverUrl);
  if (!serverUrl) return { ok: false, message: 'Enter an https:// server URL.' };
  const code = normalizePairingCode(input.code);

  await store.update(({ settings }) =>
    settings.serverUrl === serverUrl ? undefined : { settings: { ...settings, serverUrl, deviceToken: null, deviceId: null } },
  );
  if (!code) return { ok: false, message: 'Enter the 8-character code from the Finis app.' };

  try {
    const api = createApi({ fetch: deps.fetch, baseUrl: serverUrl, timeoutMs: deps.timeoutMs });
    const { data } = await api.redeem(code, { name: input.deviceName, clientVersion: input.clientVersion });
    if (typeof data?.token !== 'string' || !data.token) throw new SyncError('invalid_response', 'Unexpected response from the sync server');
    await store.update(({ settings }) => ({
      settings: { ...settings, serverUrl, deviceToken: data.token, deviceId: typeof data.deviceId === 'string' ? data.deviceId : null },
      sync: { ...defaultSyncState(), status: 'connecting', message: 'Connecting…', pushedRevision: settings.listsRevision },
    }));
    return { ok: true };
  } catch (error) {
    return { ok: false, message: pairingMessage(error) };
  }
}

/** @param {Store} store */
export async function unpairDevice(store) {
  await store.update(({ settings }) => ({
    settings: { ...settings, deviceToken: null, deviceId: null },
    sync: { ...defaultSyncState(), status: settings.serverUrl ? 'unpaired' : 'disabled', message: settings.serverUrl ? 'Not paired' : DISABLED_MESSAGE },
  }));
}

/** @param {unknown} error */
function pairingMessage(error) {
  if (!(error instanceof SyncError)) return 'Pairing failed.';
  if (error.code === 'pairing_code_expired') return 'That code has expired. Create a new one in the Finis app.';
  if (error.code === 'pairing_code_invalid' || error.status === 404) return 'That code isn’t valid. Check it in the Finis app.';
  return error.message;
}
