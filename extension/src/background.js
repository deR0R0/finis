import { buildRules, serverHost } from './rules.js';
import { STORAGE_KEYS, createStore, defaultSettings, effectiveFilter, isSessionActive } from './state.js';
import { pairDevice, runSyncCycle, unpairDevice } from './sync.js';

const store = createStore(chrome.storage.local);
const ALARMS = Object.freeze({ sessionEnd: 'finis.session-end', sync: 'finis.sync' });
const SYNC_PERIOD_MINUTES = 0.5;
const BLOCKED_PAGE_URL = chrome.runtime.getURL('blocked.html');

/** @type {Promise<void>} */
let refreshQueue = Promise.resolve();
/** @type {Promise<unknown> | null} */
let syncInFlight = null;

function refresh() {
  refreshQueue = refreshQueue.then(applyState).catch((error) => console.error('Finis: refresh failed', error));
  return refreshQueue;
}

async function applyState() {
  const now = Date.now();
  let state = await store.read();
  if (state.session && !isSessionActive(state.session, now)) {
    await store.write({ session: null });
    state = { ...state, session: null };
  }

  const filter = effectiveFilter(state, now);
  const host = serverHost(state.settings.serverUrl);
  const addRules = buildRules(filter, { blockedPageUrl: BLOCKED_PAGE_URL, alwaysAllowedHosts: host ? [host] : [] });
  const existing = await chrome.declarativeNetRequest.getDynamicRules();
  await chrome.declarativeNetRequest.updateDynamicRules({ removeRuleIds: existing.map((rule) => rule.id), addRules });

  await chrome.action.setBadgeBackgroundColor({ color: '#7DD3FC' });
  await chrome.action.setBadgeTextColor({ color: '#000000' });
  await chrome.action.setBadgeText({ text: filter.active ? 'ON' : '' });

  if (filter.active && state.session) {
    await chrome.alarms.create(ALARMS.sessionEnd, { when: state.session.endsAt });
  } else {
    await chrome.alarms.clear(ALARMS.sessionEnd);
  }

  if (state.settings.serverUrl && state.settings.deviceToken) {
    if (!(await chrome.alarms.get(ALARMS.sync))) {
      await chrome.alarms.create(ALARMS.sync, { delayInMinutes: SYNC_PERIOD_MINUTES, periodInMinutes: SYNC_PERIOD_MINUTES });
    }
  } else {
    await chrome.alarms.clear(ALARMS.sync);
  }
}

function sync() {
  syncInFlight ??= runSyncCycle(store, { fetch: (...args) => fetch(...args) })
    .catch((error) => console.error('Finis: sync failed', error))
    .finally(() => {
      syncInFlight = null;
    });
  return syncInFlight;
}

async function syncNow() {
  await store.update(({ sync: state }) => ({ sync: { ...state, nextAttemptAt: 0 } }));
  await sync();
}

/** @param {any} message */
async function handleMessage(message) {
  switch (message?.type) {
    case 'pair': {
      const result = await pairDevice(
        store,
        {
          serverUrl: message.serverUrl,
          code: message.code,
          deviceName: deviceName(),
          clientVersion: chrome.runtime.getManifest().version,
        },
        { fetch: (...args) => fetch(...args) },
      );
      if (result.ok) void sync();
      return result;
    }
    case 'unpair':
      await unpairDevice(store);
      return { ok: true };
    case 'sync-now':
      await syncNow();
      return { ok: true };
    default:
      return { ok: false, message: 'Unknown message' };
  }
}

function deviceName() {
  const platform = /** @type {any} */ (navigator).userAgentData?.platform;
  return platform ? `Finis Focus on ${platform}` : 'Finis Focus';
}

chrome.runtime.onInstalled.addListener(async ({ reason }) => {
  if (reason === 'install') await store.write({ settings: defaultSettings() });
  await refresh();
  void sync();
});

chrome.runtime.onStartup.addListener(() => {
  void refresh();
  void sync();
});

chrome.storage.onChanged.addListener((changes, area) => {
  if (area !== 'local') return;
  if (changes[STORAGE_KEYS.settings] || changes[STORAGE_KEYS.session]) void refresh();
  if (changes[STORAGE_KEYS.settings]) void sync();
});

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === ALARMS.sessionEnd) void refresh();
  if (alarm.name === ALARMS.sync) void sync();
});

chrome.runtime.onMessage.addListener((message, sender, sendResponse) => {
  if (sender.id !== chrome.runtime.id) return false;
  handleMessage(message).then(sendResponse, (error) => sendResponse({ ok: false, message: String(error?.message ?? error) }));
  return true;
});

void refresh();
