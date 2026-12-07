import { hostOf } from './src/domains.js';
import { formatRemaining } from './src/format.js';
import { createStore, isSessionActive } from './src/state.js';
import { mountStarfield } from './src/ui/starfield.js';

const store = createStore(chrome.storage.local);
const $ = (/** @type {string} */ id) => /** @type {HTMLElement} */ (document.getElementById(id));

const originalUrl = location.search.startsWith('?url=') ? location.search.slice(5) : '';
const host = hostOf(originalUrl);
const safeUrl = host ? originalUrl : null;

/** @type {import('./src/state.js').Session | null} */
let session = null;

function renderHeadline() {
  const headline = $('headline');
  if (!host) return;
  const domain = document.createElement('span');
  domain.className = 'domain';
  domain.textContent = host;
  headline.replaceChildren(domain, ' is blocked during your focus session');
  document.title = `${host} is blocked · Finis Focus`;
}

function render() {
  const now = Date.now();
  const active = isSessionActive(session, now);
  $('countdown-block').hidden = !active;
  $('eyebrow').textContent = active ? 'Deep Focus' : 'Session complete';
  if (active && session) {
    $('remaining').textContent = formatRemaining(session.endsAt - now);
    return;
  }
  $('headline').textContent = 'Your focus session is over';
  const next = /** @type {HTMLAnchorElement} */ ($('continue'));
  if (safeUrl && host) {
    next.href = safeUrl;
    next.textContent = `Continue to ${host}`;
    next.hidden = false;
  }
}

$('back').addEventListener('click', async () => {
  if (history.length > 1) {
    history.back();
    return;
  }
  const tab = await chrome.tabs.getCurrent();
  if (tab?.id !== undefined) await chrome.tabs.remove(tab.id);
});

chrome.storage.onChanged.addListener(async (_changes, area) => {
  if (area !== 'local') return;
  ({ session } = await store.read());
  render();
});

mountStarfield(/** @type {HTMLElement} */ (document.querySelector('.starfield')), { count: 140, seed: 0xb10cced });
renderHeadline();
({ session } = await store.read());
render();
setInterval(render, 1000);
