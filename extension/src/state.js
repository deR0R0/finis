import { DEFAULT_ALLOWED_DOMAINS, DEFAULT_BLOCKED_DOMAINS, normalizeMode } from './defaults.js';
import { normalizeDomain, normalizeDomainList } from './domains.js';

/** @typedef {import('./defaults.js').FilterMode} FilterMode */
/** @typedef {'blockedDomains' | 'allowedDomains'} ListKey */

/**
 * @typedef {object} DeepFocus
 * @property {FilterMode} mode
 * @property {string[]} blockedDomains
 * @property {string[]} allowedDomains
 */

/**
 * @typedef {DeepFocus & {
 *   serverUrl: string,
 *   deviceToken: string | null,
 *   deviceId: string | null,
 *   listsRevision: number,
 * }} Settings
 */

/**
 * @typedef {object} Session
 * @property {string} sessionId
 * @property {'manual' | 'server'} source
 * @property {number} startedAt Epoch milliseconds.
 * @property {number} endsAt Epoch milliseconds.
 * @property {DeepFocus} [deepFocus] Filter snapshot sent by the app; overrides local settings.
 */

/**
 * @typedef {'disabled' | 'unpaired' | 'connecting' | 'connected' | 'offline' | 'error'} SyncStatus
 *
 * @typedef {object} SyncState
 * @property {SyncStatus} status
 * @property {string} message
 * @property {number | null} lastSyncAt
 * @property {number} failures
 * @property {number} nextAttemptAt
 * @property {string | null} focusEtag
 * @property {string | null} websitesEtag
 * @property {number | null} pushedRevision listsRevision last known to match the server.
 */

/** @typedef {{ settings: Settings, session: Session | null, sync: SyncState }} AppState */

export const STORAGE_KEYS = Object.freeze({
  settings: 'finis.settings',
  session: 'finis.session',
  sync: 'finis.sync',
});

export const LIST_FOR_MODE = Object.freeze({ blocklist: 'blockedDomains', allowlist: 'allowedDomains' });

/** @returns {Settings} */
export function defaultSettings() {
  return {
    mode: 'blocklist',
    blockedDomains: [...DEFAULT_BLOCKED_DOMAINS],
    allowedDomains: [...DEFAULT_ALLOWED_DOMAINS],
    serverUrl: '',
    deviceToken: null,
    deviceId: null,
    listsRevision: 0,
  };
}

/** @returns {SyncState} */
export function defaultSyncState() {
  return {
    status: 'disabled',
    message: '',
    lastSyncAt: null,
    failures: 0,
    nextAttemptAt: 0,
    focusEtag: null,
    websitesEtag: null,
    pushedRevision: null,
  };
}

/** @param {any} raw @returns {Settings} */
export function normalizeSettings(raw) {
  const base = defaultSettings();
  if (!raw || typeof raw !== 'object') return base;
  return {
    mode: normalizeMode(raw.mode),
    blockedDomains: Array.isArray(raw.blockedDomains) ? normalizeDomainList(raw.blockedDomains) : base.blockedDomains,
    allowedDomains: Array.isArray(raw.allowedDomains) ? normalizeDomainList(raw.allowedDomains) : base.allowedDomains,
    serverUrl: typeof raw.serverUrl === 'string' ? raw.serverUrl : '',
    deviceToken: typeof raw.deviceToken === 'string' && raw.deviceToken ? raw.deviceToken : null,
    deviceId: typeof raw.deviceId === 'string' && raw.deviceId ? raw.deviceId : null,
    listsRevision: Number.isInteger(raw.listsRevision) ? raw.listsRevision : 0,
  };
}

/** @param {any} raw @returns {DeepFocus | undefined} */
export function normalizeDeepFocus(raw) {
  if (!raw || typeof raw !== 'object') return undefined;
  return {
    mode: normalizeMode(raw.mode),
    blockedDomains: normalizeDomainList(raw.blockedDomains),
    allowedDomains: normalizeDomainList(raw.allowedDomains),
  };
}

/** @param {any} raw @returns {Session | null} */
export function normalizeSession(raw) {
  if (!raw || typeof raw !== 'object') return null;
  if (typeof raw.sessionId !== 'string' || !Number.isFinite(raw.endsAt)) return null;
  const session = {
    sessionId: raw.sessionId,
    source: raw.source === 'server' ? 'server' : 'manual',
    startedAt: Number.isFinite(raw.startedAt) ? raw.startedAt : raw.endsAt,
    endsAt: raw.endsAt,
  };
  const deepFocus = normalizeDeepFocus(raw.deepFocus);
  return /** @type {Session} */ (deepFocus ? { ...session, deepFocus } : session);
}

/** @param {any} raw @returns {SyncState} */
export function normalizeSyncState(raw) {
  return { ...defaultSyncState(), ...(raw && typeof raw === 'object' ? raw : {}) };
}

/** @param {Session | null} session @param {number} now */
export function isSessionActive(session, now) {
  return Boolean(session && session.endsAt > now);
}

/**
 * The filter in effect right now: the app's snapshot during a synced session,
 * otherwise the local settings.
 * @param {AppState} state
 * @param {number} now
 */
export function effectiveFilter({ settings, session }, now) {
  const source = session?.deepFocus ?? settings;
  return {
    active: isSessionActive(session, now),
    mode: source.mode,
    blockedDomains: source.blockedDomains,
    allowedDomains: source.allowedDomains,
  };
}

/** @param {number} minutes @param {number} now @returns {Session} */
export function createManualSession(minutes, now) {
  return {
    sessionId: crypto.randomUUID(),
    source: 'manual',
    startedAt: now,
    endsAt: now + Math.round(minutes * 60_000),
  };
}

/**
 * @typedef {{ ok: true, settings: Settings, session: Session | null } | { ok: false, reason: 'invalid' | 'locked' }} EditResult
 */

/**
 * Adds a domain to a list. During a session only edits that make filtering
 * stricter are accepted, so blocking holds until the session ends.
 * @param {AppState} state @param {ListKey} list @param {string} input @param {number} now
 * @returns {EditResult}
 */
export function addDomain(state, list, input, now) {
  const domain = normalizeDomain(input);
  if (!domain) return { ok: false, reason: 'invalid' };
  if (list === 'allowedDomains' && isEditLocked(state, list, now)) return { ok: false, reason: 'locked' };
  const add = (/** @type {string[]} */ domains) => (domains.includes(domain) ? domains : [...domains, domain]);
  return edit(state, list, add);
}

/**
 * @param {AppState} state @param {ListKey} list @param {string} domain @param {number} now
 * @returns {EditResult}
 */
export function removeDomain(state, list, domain, now) {
  if (list === 'blockedDomains' && isEditLocked(state, list, now)) return { ok: false, reason: 'locked' };
  return edit(state, list, (domains) => domains.filter((entry) => entry !== domain));
}

/**
 * @param {AppState} state @param {ListKey} list @param {number} now
 * @returns {EditResult}
 */
export function restoreDefaults(state, list, now) {
  if (isEditLocked(state, list, now)) return { ok: false, reason: 'locked' };
  const defaults = list === 'blockedDomains' ? DEFAULT_BLOCKED_DOMAINS : DEFAULT_ALLOWED_DOMAINS;
  return edit(state, list, () => [...defaults], false);
}

/**
 * @param {AppState} state @param {FilterMode} mode @param {number} now
 * @returns {EditResult}
 */
export function setMode(state, mode, now) {
  if (isSessionActive(state.session, now)) return { ok: false, reason: 'locked' };
  const settings = { ...state.settings, mode: normalizeMode(mode), listsRevision: state.settings.listsRevision + 1 };
  return { ok: true, settings, session: state.session };
}

/**
 * Whether loosening edits to `list` are blocked because it drives the running session.
 * @param {AppState} state @param {ListKey} list @param {number} now
 */
export function isEditLocked(state, list, now) {
  const filter = effectiveFilter(state, now);
  return filter.active && LIST_FOR_MODE[filter.mode] === list;
}

/**
 * @param {AppState} state @param {ListKey} list
 * @param {(domains: string[]) => string[]} change
 * @param {boolean} [applyToSnapshot]
 * @returns {EditResult}
 */
function edit(state, list, change, applyToSnapshot = true) {
  const settings = { ...state.settings, [list]: change(state.settings[list]) };
  settings.listsRevision = state.settings.listsRevision + 1;
  let session = state.session;
  if (applyToSnapshot && session?.deepFocus) {
    session = { ...session, deepFocus: { ...session.deepFocus, [list]: change(session.deepFocus[list]) } };
  }
  return { ok: true, settings, session };
}

/**
 * A small async store over a `chrome.storage` area.
 * @param {Pick<chrome.storage.StorageArea, 'get' | 'set'>} area
 */
export function createStore(area) {
  /** @returns {Promise<AppState>} */
  async function read() {
    const raw = await area.get(Object.values(STORAGE_KEYS));
    return {
      settings: normalizeSettings(raw[STORAGE_KEYS.settings]),
      session: normalizeSession(raw[STORAGE_KEYS.session]),
      sync: normalizeSyncState(raw[STORAGE_KEYS.sync]),
    };
  }

  /** @param {Partial<AppState>} patch */
  async function write(patch) {
    /** @type {Record<string, unknown>} */
    const items = {};
    for (const key of /** @type {(keyof AppState)[]} */ (Object.keys(patch))) {
      if (patch[key] !== undefined) items[STORAGE_KEYS[key]] = patch[key];
    }
    if (Object.keys(items).length > 0) await area.set(items);
  }

  /** @param {(state: AppState) => Partial<AppState> | undefined} change */
  async function update(change) {
    const patch = change(await read());
    if (patch) await write(patch);
    return read();
  }

  return { read, write, update };
}
