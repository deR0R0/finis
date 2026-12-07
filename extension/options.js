import { formatSiteCount } from './src/format.js';
import { LIST_FOR_MODE, addDomain, createStore, effectiveFilter, isEditLocked, removeDomain, restoreDefaults, setMode } from './src/state.js';
import { DISABLED_MESSAGE } from './src/sync.js';
import { describeSync } from './src/ui/sync-status.js';
import { mountStarfield } from './src/ui/starfield.js';

/** @typedef {import('./src/state.js').AppState} AppState */
/** @typedef {import('./src/state.js').ListKey} ListKey */

const store = createStore(chrome.storage.local);
const $ = (/** @type {string} */ id) => /** @type {any} */ (document.getElementById(id));
const LOCKED_MESSAGE = 'Locked until the focus session ends.';

/** @type {AppState | null} */
let state = null;

function render() {
  if (!state) return;
  const now = Date.now();
  const filter = effectiveFilter(state, now);

  for (const button of document.querySelectorAll('#modes button')) {
    const mode = /** @type {HTMLButtonElement} */ (button).dataset.mode;
    button.setAttribute('aria-checked', String(mode === state.settings.mode));
    /** @type {HTMLButtonElement} */ (button).disabled = filter.active;
  }
  $('mode-hint').textContent = filter.active ? 'Mode is locked during a focus session.' : 'Both lists are kept when you switch.';
  $('lock-note').hidden = !filter.active;

  for (const section of /** @type {NodeListOf<HTMLElement>} */ (document.querySelectorAll('.list'))) {
    renderList(section, /** @type {ListKey} */ (section.dataset.list), now);
  }
  renderSync(now);
}

/** @param {HTMLElement} section @param {ListKey} list @param {number} now */
function renderList(section, list, now) {
  if (!state) return;
  const domains = state.settings[list];
  const locked = isEditLocked(state, list, now);
  const active = LIST_FOR_MODE[state.settings.mode] === list;

  section.dataset.active = String(active);
  /** @type {HTMLElement} */ (section.querySelector('[data-badge]')).hidden = !active;
  /** @type {HTMLElement} */ (section.querySelector('[data-count]')).textContent = formatSiteCount(domains.length);
  const canAdd = !(locked && list === 'allowedDomains');
  for (const control of section.querySelectorAll('[data-add] input, [data-add] button')) {
    /** @type {HTMLInputElement} */ (control).disabled = !canAdd;
  }
  /** @type {HTMLButtonElement} */ (section.querySelector('[data-restore]')).disabled = locked;

  const canRemove = !(locked && list === 'blockedDomains');
  const entries = /** @type {HTMLElement} */ (section.querySelector('[data-entries]'));
  entries.replaceChildren(
    ...domains.map((domain) => {
      const item = document.createElement('li');
      const name = document.createElement('span');
      name.className = 'entry-domain';
      name.textContent = domain;
      const remove = document.createElement('button');
      remove.type = 'button';
      remove.className = 'entry-remove';
      remove.textContent = '×';
      remove.disabled = !canRemove;
      remove.setAttribute('aria-label', `Remove ${domain}`);
      remove.title = canRemove ? `Remove ${domain}` : LOCKED_MESSAGE;
      remove.addEventListener('click', () => edit(section, (current, time) => removeDomain(current, list, domain, time)));
      item.append(name, remove);
      return item;
    }),
  );
  if (domains.length === 0) {
    const empty = document.createElement('li');
    empty.className = 'entries-empty';
    empty.textContent = 'No sites yet';
    entries.append(empty);
  }
}

/** @param {number} now */
function renderSync(now) {
  if (!state) return;
  const { settings, sync } = state;
  const paired = Boolean(settings.serverUrl && settings.deviceToken);
  const description = describeSync(sync, now);

  $('sync-label').textContent = description.label;
  $('sync-dot').dataset.tone = description.tone;
  $('sync-form').hidden = paired;
  $('paired').hidden = !paired;
  $('paired-detail').textContent = paired ? `Paired with ${new URL(settings.serverUrl).host}` : '';

  const urlInput = /** @type {HTMLInputElement} */ ($('server-url'));
  if (document.activeElement !== urlInput && !urlInput.value) urlInput.value = settings.serverUrl;
  const empty = !urlInput.value.trim();
  $('connect').disabled = empty;
  $('pairing-code').disabled = empty;

  const detail = $('sync-detail');
  if (!paired && empty) {
    detail.textContent = DISABLED_MESSAGE;
    detail.dataset.tone = 'muted';
  } else if (detail.dataset.tone !== 'error' || paired) {
    detail.textContent = sync.status === 'disabled' ? '' : description.detail;
    detail.dataset.tone = description.tone;
  }
}

/**
 * @param {HTMLElement | null} section
 * @param {(state: AppState, now: number) => import('./src/state.js').EditResult} change
 */
async function edit(section, change) {
  const current = await store.read();
  const result = change(current, Date.now());
  const error = section?.querySelector('[data-error]');
  if (error) error.textContent = result.ok ? '' : result.reason === 'invalid' ? 'Enter a domain like example.com.' : LOCKED_MESSAGE;
  if (result.ok) await store.write({ settings: result.settings, session: result.session });
  return result.ok;
}

for (const section of /** @type {NodeListOf<HTMLElement>} */ (document.querySelectorAll('.list'))) {
  const list = /** @type {ListKey} */ (section.dataset.list);
  const form = /** @type {HTMLFormElement} */ (section.querySelector('[data-add]'));
  form.addEventListener('submit', async (event) => {
    event.preventDefault();
    const input = /** @type {HTMLInputElement} */ (form.elements.namedItem('domain'));
    if (await edit(section, (current, now) => addDomain(current, list, input.value, now))) input.value = '';
    input.focus();
  });
  section.querySelector('[data-restore]')?.addEventListener('click', () => edit(section, (current, now) => restoreDefaults(current, list, now)));
}

for (const button of /** @type {NodeListOf<HTMLButtonElement>} */ (document.querySelectorAll('#modes button'))) {
  button.addEventListener('click', () => edit(null, (current, now) => setMode(current, /** @type {any} */ (button.dataset.mode), now)));
}

$('server-url').addEventListener('input', () => state && renderSync(Date.now()));

$('sync-form').addEventListener('submit', async (/** @type {SubmitEvent} */ event) => {
  event.preventDefault();
  const connect = /** @type {HTMLButtonElement} */ ($('connect'));
  const detail = $('sync-detail');
  connect.disabled = true;
  detail.textContent = 'Connecting…';
  detail.dataset.tone = 'muted';
  const result = await chrome.runtime.sendMessage({ type: 'pair', serverUrl: $('server-url').value, code: $('pairing-code').value });
  connect.disabled = false;
  if (result?.ok) {
    $('pairing-code').value = '';
    detail.dataset.tone = 'accent';
  } else {
    detail.textContent = result?.message ?? 'Pairing failed.';
    detail.dataset.tone = 'error';
  }
});

$('sync-now').addEventListener('click', () => chrome.runtime.sendMessage({ type: 'sync-now' }));
$('disconnect').addEventListener('click', async () => {
  await chrome.runtime.sendMessage({ type: 'unpair' });
  $('server-url').value = state?.settings.serverUrl ?? '';
});

chrome.storage.onChanged.addListener(async (_changes, area) => {
  if (area !== 'local') return;
  state = await store.read();
  render();
});

mountStarfield(/** @type {HTMLElement} */ (document.querySelector('.starfield')), { count: 90, seed: 0x5eed1234 });
state = await store.read();
render();
setInterval(render, 5000);
