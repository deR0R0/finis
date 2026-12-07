import { FOCUS_DURATIONS_MINUTES } from './src/defaults.js';
import { hostOf, matchesDomain } from './src/domains.js';
import { formatRemaining, formatSiteCount } from './src/format.js';
import {
  LIST_FOR_MODE,
  addDomain,
  createManualSession,
  createStore,
  effectiveFilter,
  isEditLocked,
  removeDomain,
  setMode,
} from './src/state.js';
import { describeSync } from './src/ui/sync-status.js';
import { mountStarfield } from './src/ui/starfield.js';

const store = createStore(chrome.storage.local);
const $ = (/** @type {string} */ id) => /** @type {HTMLElement} */ (document.getElementById(id));

let selectedMinutes = FOCUS_DURATIONS_MINUTES[0];
/** @type {import('./src/state.js').AppState | null} */
let state = null;
/** @type {string | null} */
let currentHost = null;

function renderDurations() {
  const group = $('durations');
  group.replaceChildren(
    ...FOCUS_DURATIONS_MINUTES.map((minutes) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.setAttribute('role', 'radio');
      button.textContent = `${minutes} min`;
      button.setAttribute('aria-checked', String(minutes === selectedMinutes));
      button.addEventListener('click', () => {
        selectedMinutes = minutes;
        renderDurations();
      });
      return button;
    }),
  );
}

function render() {
  if (!state) return;
  const now = Date.now();
  const filter = effectiveFilter(state, now);
  const session = filter.active ? state.session : null;

  const status = $('status');
  if (session) {
    const time = document.createElement('span');
    time.className = 'time';
    time.textContent = formatRemaining(session.endsAt - now);
    status.replaceChildren('Focusing · ', time, ' left');
  } else {
    status.textContent = 'Not focusing';
  }
  status.dataset.active = String(Boolean(session));
  $('status-detail').textContent = session
    ? session.source === 'server'
      ? 'Started in the Finis app'
      : 'Blocking holds until the session ends'
    : 'Start a session to block distractions';

  $('start-controls').hidden = Boolean(session);
  $('stop').hidden = session?.source !== 'manual';

  for (const button of /** @type {NodeListOf<HTMLButtonElement>} */ (document.querySelectorAll('#modes button'))) {
    button.setAttribute('aria-checked', String(button.dataset.mode === filter.mode));
    button.disabled = filter.active;
    button.title = filter.active ? 'Mode is locked during a focus session' : '';
  }
  const list = filter.mode === 'blocklist' ? filter.blockedDomains : filter.allowedDomains;
  $('count').textContent = `${formatSiteCount(list.length)} ${filter.mode === 'blocklist' ? 'blocked' : 'allowed'}`;

  renderSite(filter, now);

  const sync = describeSync(state.sync, now);
  $('sync-label').textContent = sync.label;
  $('sync-dot').dataset.tone = sync.tone;
  $('sync').title = sync.detail;
}

/** @param {ReturnType<typeof effectiveFilter>} filter @param {number} now */
function renderSite(filter, now) {
  const action = /** @type {HTMLButtonElement} */ ($('site-action'));
  const hint = $('site-hint');
  $('site').hidden = !currentHost;
  if (!currentHost || !state) {
    hint.textContent = 'Open a website to block or allow it.';
    return;
  }

  const listKey = LIST_FOR_MODE[filter.mode];
  const listed = filter[listKey].find((domain) => matchesDomain(/** @type {string} */ (currentHost), domain));
  const locked = isEditLocked(state, listKey, now);
  $('site-host').textContent = currentHost;

  if (filter.mode === 'blocklist') {
    action.textContent = listed ? 'Unblock' : 'Block this site';
    action.disabled = Boolean(listed) && locked;
    hint.textContent = !listed ? '' : locked ? `${listed} stays blocked until the session ends.` : coveredBy(listed, 'blocklist');
  } else {
    action.textContent = listed ? 'Remove' : 'Allow this site';
    action.disabled = !listed && locked;
    hint.textContent = listed ? coveredBy(listed, 'allowlist') : locked ? 'New sites can be allowed after the session.' : '';
  }
  action.dataset.listed = listed ?? '';
  action.dataset.list = listKey;
}

/** @param {string} listed @param {string} list */
function coveredBy(listed, list) {
  return listed === currentHost ? `On your ${list}.` : `Covered by ${listed} on your ${list}.`;
}

/** @param {(state: import('./src/state.js').AppState, now: number) => import('./src/state.js').EditResult} change */
async function applyEdit(change) {
  const current = await store.read();
  const result = change(current, Date.now());
  if (result.ok) await store.write({ settings: result.settings, session: result.session });
}

async function loadCurrentHost() {
  const [tab] = await chrome.tabs.query({ active: true, currentWindow: true });
  const url = tab?.url ?? '';
  const blockedPage = chrome.runtime.getURL('blocked.html');
  const original = url.startsWith(blockedPage) ? new URL(url).search.replace(/^\?url=/, '') : url;
  currentHost = hostOf(original);
}

$('start').addEventListener('click', async () => {
  await store.write({ session: createManualSession(selectedMinutes, Date.now()) });
});

$('stop').addEventListener('click', async () => {
  const { session } = await store.read();
  if (session?.source === 'manual') await store.write({ session: null });
});

for (const button of /** @type {NodeListOf<HTMLButtonElement>} */ (document.querySelectorAll('#modes button'))) {
  button.addEventListener('click', () => applyEdit((current, now) => setMode(current, /** @type {any} */ (button.dataset.mode), now)));
}

$('site-action').addEventListener('click', (event) => {
  const button = /** @type {HTMLButtonElement} */ (event.currentTarget);
  const list = /** @type {import('./src/state.js').ListKey} */ (button.dataset.list);
  const listed = button.dataset.listed;
  void applyEdit((current, now) =>
    listed ? removeDomain(current, list, listed, now) : addDomain(current, list, /** @type {string} */ (currentHost), now),
  );
});

$('open-options').addEventListener('click', () => {
  void chrome.runtime.openOptionsPage();
  window.close();
});

chrome.storage.onChanged.addListener(async (_changes, area) => {
  if (area !== 'local') return;
  state = await store.read();
  render();
});

mountStarfield(/** @type {HTMLElement} */ (document.querySelector('.starfield')), { count: 28 });
renderDurations();
[state] = await Promise.all([store.read(), loadCurrentHost()]);
render();
setInterval(render, 1000);
