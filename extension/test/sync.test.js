import assert from 'node:assert/strict';
import { beforeEach, describe, it } from 'node:test';
import { STORAGE_KEYS, defaultSettings } from '../src/state.js';
import {
  DISABLED_MESSAGE,
  SYNC_DEFAULTS,
  backoffDelay,
  normalizePairingCode,
  normalizeServerUrl,
  pairDevice,
  reconcileSession,
  runSyncCycle,
} from '../src/sync.js';
import { json, memoryStore, mockFetch, notModified } from './helpers.js';

const NOW = Date.UTC(2025, 0, 1, 9);
const SERVER = 'https://sync.finis.test';
const clock = () => NOW;
const noJitter = () => 0.5;
const websites = { mode: 'blocklist', blockedDomains: ['youtube.com'], allowedDomains: ['github.com'], updatedAt: '2025-01-01T08:00:00Z' };
const inactive = { active: false, sessionId: null, startedAt: null, endsAt: null, deepFocus: null, revision: 3, updatedAt: '2025-01-01T08:00:00Z' };
const activeState = {
  active: true,
  sessionId: 'session-1',
  startedAt: new Date(NOW - 60_000).toISOString(),
  endsAt: new Date(NOW + 25 * 60_000).toISOString(),
  deepFocus: { mode: 'allowlist', blockedDomains: [], allowedDomains: ['github.com'] },
  revision: 4,
  updatedAt: new Date(NOW - 60_000).toISOString(),
};

/** A paired, in-sync store. */
function pairedStore(sync = {}) {
  const settings = { ...defaultSettings(), serverUrl: SERVER, deviceToken: 'device-token', deviceId: 'dev_1' };
  return memoryStore({
    [STORAGE_KEYS.settings]: settings,
    [STORAGE_KEYS.sync]: { status: 'connected', failures: 0, nextAttemptAt: 0, focusEtag: null, websitesEtag: null, pushedRevision: 0, ...sync },
  });
}

describe('sync gate', () => {
  it('is disabled without a server URL and never calls fetch', async () => {
    const { store } = memoryStore();
    const { fetch, calls } = mockFetch([]);
    const sync = await runSyncCycle(store, { fetch, now: clock });
    assert.equal(sync.status, 'disabled');
    assert.equal(sync.message, DISABLED_MESSAGE);
    assert.equal(calls.length, 0);
  });

  it('reports unpaired when there is a URL but no token', async () => {
    const { store } = memoryStore({ [STORAGE_KEYS.settings]: { serverUrl: SERVER } });
    const { fetch, calls } = mockFetch([]);
    assert.equal((await runSyncCycle(store, { fetch, now: clock })).status, 'unpaired');
    assert.equal(calls.length, 0);
  });
});

describe('sync cycle', () => {
  it('pulls lists and focus state, then sends ETags on the next cycle', async () => {
    const { store } = pairedStore();
    const first = mockFetch([() => json(websites, { etag: '"w1"' }), () => json(activeState, { etag: '"f4"' })]);
    const sync = await runSyncCycle(store, { fetch: first.fetch, now: clock, waitSeconds: 30 });

    assert.equal(sync.status, 'connected');
    assert.equal(first.calls[0].url, `${SERVER}/v1/deep-focus/websites`);
    assert.equal(first.calls[0].headers.Authorization, 'Bearer device-token');
    assert.equal(first.calls[1].url, `${SERVER}/v1/focus/state`, 'no long-poll without an ETag');

    const state = await store.read();
    assert.deepEqual(state.settings.blockedDomains, ['youtube.com']);
    assert.equal(state.session?.source, 'server');
    assert.equal(state.session?.deepFocus?.mode, 'allowlist');
    assert.equal(state.sync.focusEtag, '"f4"');
    assert.equal(state.sync.websitesEtag, '"w1"');

    const second = mockFetch([() => notModified('"w1"'), () => notModified('"f4"')]);
    await runSyncCycle(store, { fetch: second.fetch, now: clock, waitSeconds: 30 });
    assert.equal(second.calls[0].headers['If-None-Match'], '"w1"');
    assert.equal(second.calls[1].url, `${SERVER}/v1/focus/state?wait=30`);
    assert.equal(second.calls[1].headers['If-None-Match'], '"f4"');
    assert.deepEqual(await store.read(), state, '304 leaves state untouched');
  });

  it('ends a server session when the server reports none', async () => {
    const { store } = pairedStore({ focusEtag: '"f4"', websitesEtag: '"w1"' });
    await store.write({ session: reconcileSession(null, activeState, NOW) });
    const { fetch } = mockFetch([() => notModified('"w1"'), () => json(inactive, { etag: '"f5"' })]);
    await runSyncCycle(store, { fetch, now: clock });
    assert.equal((await store.read()).session, null);
  });

  it('pushes local list edits with If-Match', async () => {
    const { store } = pairedStore({ websitesEtag: '"w1"', focusEtag: '"f3"' });
    await store.update(({ settings }) => ({ settings: { ...settings, blockedDomains: ['example.com'], listsRevision: 1 } }));
    const { fetch, calls } = mockFetch([() => json({ ...websites, blockedDomains: ['example.com'] }, { etag: '"w2"' }), () => notModified('"f3"')]);
    await runSyncCycle(store, { fetch, now: clock });

    assert.equal(calls[0].init.method, 'PUT');
    assert.equal(calls[0].headers['If-Match'], '"w1"');
    assert.deepEqual(JSON.parse(String(calls[0].init.body)).blockedDomains, ['example.com']);
    const { sync } = await store.read();
    assert.equal(sync.websitesEtag, '"w2"');
    assert.equal(sync.pushedRevision, 1);
  });

  it('adopts the server copy after a 412 conflict', async () => {
    const { store } = pairedStore({ websitesEtag: '"w1"', focusEtag: '"f3"' });
    await store.update(({ settings }) => ({ settings: { ...settings, blockedDomains: ['example.com'], listsRevision: 1 } }));
    const { fetch, calls } = mockFetch([
      () => json({ code: 'precondition_failed' }, { status: 412 }),
      () => json(websites, { etag: '"w9"' }),
      () => notModified('"f3"'),
    ]);
    const sync = await runSyncCycle(store, { fetch, now: clock });
    assert.equal(sync.status, 'connected');
    assert.equal(calls[1].init.method, 'GET');
    const state = await store.read();
    assert.deepEqual(state.settings.blockedDomains, ['youtube.com']);
    assert.equal(state.sync.pushedRevision, state.settings.listsRevision);
  });
});

describe('failures', () => {
  /** @type {ReturnType<typeof pairedStore>['store']} */
  let store;
  beforeEach(() => {
    ({ store } = pairedStore());
  });

  it('goes offline with exponential backoff and skips cycles until the retry time', async () => {
    const offline = () => Promise.reject(new TypeError('Failed to fetch'));
    const first = await runSyncCycle(store, { fetch: mockFetch([offline]).fetch, now: clock, random: noJitter });
    assert.equal(first.status, 'offline');
    assert.equal(first.failures, 1);
    assert.equal(first.nextAttemptAt, NOW + SYNC_DEFAULTS.backoffBaseMs);

    const skipped = mockFetch([]);
    await runSyncCycle(store, { fetch: skipped.fetch, now: () => NOW + 1_000, random: noJitter });
    assert.equal(skipped.calls.length, 0);

    const later = NOW + SYNC_DEFAULTS.backoffBaseMs;
    const second = await runSyncCycle(store, { fetch: mockFetch([offline]).fetch, now: () => later, random: noJitter });
    assert.equal(second.failures, 2);
    assert.equal(second.nextAttemptAt, later + 2 * SYNC_DEFAULTS.backoffBaseMs);
  });

  it('recovers and resets the backoff after a success', async () => {
    await runSyncCycle(store, { fetch: mockFetch([() => json({}, { status: 503 })]).fetch, now: clock, random: noJitter });
    assert.equal((await store.read()).sync.status, 'error');
    const later = () => NOW + 60_000;
    const ok = mockFetch([() => json(websites, { etag: '"w1"' }), () => json(inactive, { etag: '"f1"' })]);
    const sync = await runSyncCycle(store, { fetch: ok.fetch, now: later });
    assert.equal(sync.status, 'connected');
    assert.equal(sync.failures, 0);
    assert.equal(sync.nextAttemptAt, 0);
  });

  it('honors Retry-After on 429', async () => {
    const limited = () => json({ code: 'rate_limited' }, { status: 429, headers: { 'Retry-After': '600' } });
    const sync = await runSyncCycle(store, { fetch: mockFetch([limited]).fetch, now: clock, random: noJitter });
    assert.equal(sync.nextAttemptAt, NOW + 600_000);
  });

  it('drops the token on 401 so the user can pair again', async () => {
    const sync = await runSyncCycle(store, { fetch: mockFetch([() => json({ code: 'unauthorized' }, { status: 401 })]).fetch, now: clock });
    assert.equal(sync.status, 'unpaired');
    assert.equal((await store.read()).settings.deviceToken, null);
  });

  it('treats malformed responses as errors', async () => {
    const garbage = () => new Response('<html>', { status: 200, headers: { 'Content-Type': 'text/html' } });
    const sync = await runSyncCycle(store, { fetch: mockFetch([garbage]).fetch, now: clock, random: noJitter });
    assert.equal(sync.status, 'error');
  });

  it('caps the backoff', () => {
    assert.equal(backoffDelay(50, 0, noJitter), SYNC_DEFAULTS.backoffMaxMs);
    assert.ok(backoffDelay(1, 0, () => 0) >= SYNC_DEFAULTS.backoffBaseMs * 0.8);
    assert.ok(backoffDelay(1, 0, () => 0.999) <= SYNC_DEFAULTS.backoffBaseMs * 1.2);
  });
});

describe('reconcileSession', () => {
  const manual = { sessionId: 'local', source: 'manual', startedAt: NOW, endsAt: NOW + 60_000 };

  it('lets a server session replace a manual one', () => {
    assert.equal(reconcileSession(manual, activeState, NOW)?.sessionId, 'session-1');
  });

  it('keeps a manual session when the server is idle', () => {
    assert.equal(reconcileSession(manual, inactive, NOW), manual);
  });

  it('ignores server sessions that already ended', () => {
    assert.equal(reconcileSession(null, { ...activeState, endsAt: new Date(NOW - 1).toISOString() }, NOW), null);
  });

  it('returns the same object when nothing changed', () => {
    const session = reconcileSession(null, activeState, NOW);
    assert.equal(reconcileSession(session, activeState, NOW), session);
  });
});

describe('pairing', () => {
  it('validates server URLs and codes', () => {
    assert.equal(normalizeServerUrl('https://sync.finis.test/api/'), 'https://sync.finis.test/api');
    assert.equal(normalizeServerUrl('http://localhost:8080'), 'http://localhost:8080');
    assert.equal(normalizeServerUrl('http://sync.finis.test'), null);
    assert.equal(normalizeServerUrl(''), null);
    assert.equal(normalizePairingCode('abcd-efgh'), 'ABCDEFGH');
    assert.equal(normalizePairingCode('ABCD-EFGI'), null);
    assert.equal(normalizePairingCode('123'), null);
  });

  it('redeems a code and stores the device token', async () => {
    const { store } = memoryStore();
    const { fetch, calls } = mockFetch([() => json({ accountId: 'acc_1', deviceId: 'dev_2', token: 'secret', tokenType: 'Bearer' }, { status: 201 })]);
    const result = await pairDevice(store, { serverUrl: `${SERVER}/`, code: 'abcd-efgh', deviceName: 'Finis Focus', clientVersion: '0.1.0' }, { fetch });

    assert.deepEqual(result, { ok: true });
    assert.equal(calls[0].url, `${SERVER}/v1/devices/redeem`);
    assert.equal(calls[0].headers.Authorization, undefined);
    assert.deepEqual(JSON.parse(String(calls[0].init.body)), {
      code: 'ABCDEFGH',
      device: { name: 'Finis Focus', clientVersion: '0.1.0', platform: 'chromium-extension' },
    });
    const { settings, sync } = await store.read();
    assert.equal(settings.deviceToken, 'secret');
    assert.equal(settings.serverUrl, SERVER);
    assert.equal(sync.pushedRevision, settings.listsRevision, 'first sync pulls the app’s lists instead of overwriting them');
  });

  it('fails gracefully when the server does not exist yet', async () => {
    const { store } = memoryStore();
    const { fetch } = mockFetch([() => Promise.reject(new TypeError('Failed to fetch'))]);
    const result = await pairDevice(store, { serverUrl: SERVER, code: 'ABCDEFGH', deviceName: 'x', clientVersion: '0' }, { fetch });
    assert.deepEqual(result, { ok: false, message: 'Can’t reach the sync server' });
    assert.equal((await store.read()).settings.deviceToken, null);
  });

  it('explains invalid and expired codes', async () => {
    const { store } = memoryStore();
    const invalid = mockFetch([() => json({ code: 'pairing_code_invalid' }, { status: 400 })]);
    const input = { serverUrl: SERVER, code: 'ABCDEFGH', deviceName: 'x', clientVersion: '0' };
    assert.match((await pairDevice(store, input, { fetch: invalid.fetch })).message ?? '', /isn’t valid/);
    const expired = mockFetch([() => json({ code: 'pairing_code_expired' }, { status: 410 })]);
    assert.match((await pairDevice(store, input, { fetch: expired.fetch })).message ?? '', /expired/);
  });
});
