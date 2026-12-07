import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { DEFAULT_ALLOWED_DOMAINS, DEFAULT_BLOCKED_DOMAINS } from '../src/defaults.js';
import { formatRemaining, formatSiteCount, formatWait } from '../src/format.js';
import {
  STORAGE_KEYS,
  addDomain,
  createManualSession,
  defaultSettings,
  defaultSyncState,
  effectiveFilter,
  normalizeSession,
  normalizeSettings,
  removeDomain,
  restoreDefaults,
  setMode,
} from '../src/state.js';
import { memoryStore } from './helpers.js';

const NOW = Date.UTC(2025, 0, 1, 9);
const idle = () => ({ settings: defaultSettings(), session: null, sync: defaultSyncState() });
const focusing = (overrides = {}) => ({ ...idle(), session: { ...createManualSession(25, NOW), ...overrides } });

describe('settings', () => {
  it('fills missing fields with defaults', () => {
    const settings = normalizeSettings({ mode: 'allowlist', blockedDomains: ['WWW.Example.com'] });
    assert.equal(settings.mode, 'allowlist');
    assert.deepEqual(settings.blockedDomains, ['example.com']);
    assert.deepEqual(settings.allowedDomains, [...DEFAULT_ALLOWED_DOMAINS]);
    assert.equal(settings.serverUrl, '');
    assert.equal(settings.deviceToken, null);
    assert.deepEqual(normalizeSettings(undefined), defaultSettings());
  });

  it('keeps both lists when switching modes', () => {
    const result = setMode(idle(), 'allowlist', NOW);
    assert.ok(result.ok);
    assert.equal(result.settings.mode, 'allowlist');
    assert.deepEqual(result.settings.blockedDomains, [...DEFAULT_BLOCKED_DOMAINS]);
    assert.deepEqual(result.settings.allowedDomains, [...DEFAULT_ALLOWED_DOMAINS]);
  });
});

describe('sessions', () => {
  it('creates manual sessions that end after the chosen duration', () => {
    const session = createManualSession(50, NOW);
    assert.equal(session.source, 'manual');
    assert.equal(session.endsAt - session.startedAt, 50 * 60_000);
  });

  it('rejects malformed stored sessions', () => {
    assert.equal(normalizeSession({ endsAt: 'soon' }), null);
    assert.equal(normalizeSession(null), null);
    assert.equal(normalizeSession({ sessionId: 's', endsAt: NOW }).source, 'manual');
  });

  it('filters only while the session has time left', () => {
    assert.equal(effectiveFilter(focusing(), NOW + 1000).active, true);
    assert.equal(effectiveFilter(focusing(), NOW + 25 * 60_000).active, false);
    assert.equal(effectiveFilter(idle(), NOW).active, false);
  });

  it('prefers the app snapshot during a synced session', () => {
    const deepFocus = { mode: 'allowlist', blockedDomains: [], allowedDomains: ['github.com'] };
    const filter = effectiveFilter(focusing({ source: 'server', deepFocus }), NOW);
    assert.equal(filter.mode, 'allowlist');
    assert.deepEqual(filter.allowedDomains, ['github.com']);
  });
});

describe('editing during a session', () => {
  it('allows tightening the active blocklist', () => {
    const result = addDomain(focusing(), 'blockedDomains', 'https://www.Example.com/x', NOW);
    assert.ok(result.ok);
    assert.equal(result.settings.blockedDomains.at(-1), 'example.com');
  });

  it('refuses loosening the active list or switching mode', () => {
    assert.deepEqual(removeDomain(focusing(), 'blockedDomains', 'youtube.com', NOW), { ok: false, reason: 'locked' });
    assert.deepEqual(restoreDefaults(focusing(), 'blockedDomains', NOW), { ok: false, reason: 'locked' });
    assert.deepEqual(setMode(focusing(), 'allowlist', NOW), { ok: false, reason: 'locked' });
  });

  it('applies the same rule to the allowlist in allowlist mode', () => {
    const state = focusing();
    state.settings.mode = 'allowlist';
    assert.deepEqual(addDomain(state, 'allowedDomains', 'example.com', NOW), { ok: false, reason: 'locked' });
    assert.ok(removeDomain(state, 'allowedDomains', 'github.com', NOW).ok);
    assert.ok(removeDomain(state, 'blockedDomains', 'youtube.com', NOW).ok);
  });

  it('tightens the app snapshot too', () => {
    const deepFocus = { mode: 'blocklist', blockedDomains: ['x.com'], allowedDomains: [] };
    const result = addDomain(focusing({ source: 'server', deepFocus }), 'blockedDomains', 'example.com', NOW);
    assert.ok(result.ok);
    assert.deepEqual(result.session?.deepFocus?.blockedDomains, ['x.com', 'example.com']);
  });

  it('rejects invalid domains and bumps the revision on edits', () => {
    assert.deepEqual(addDomain(idle(), 'blockedDomains', 'not a site', NOW), { ok: false, reason: 'invalid' });
    const result = addDomain(idle(), 'blockedDomains', 'example.com', NOW);
    assert.ok(result.ok && result.settings.listsRevision === 1);
  });
});

describe('store', () => {
  it('round-trips state through a storage area', async () => {
    const { store, data } = memoryStore();
    assert.deepEqual(await store.read(), idle());
    const session = createManualSession(25, NOW);
    await store.write({ session });
    assert.deepEqual(data[STORAGE_KEYS.session], session);
    await store.write({ session: null });
    assert.equal((await store.read()).session, null);
  });
});

describe('format', () => {
  it('formats countdowns, waits and counts', () => {
    assert.equal(formatRemaining(18 * 60_000 + 41_200), '18:42');
    assert.equal(formatRemaining(90 * 60_000), '1:30:00');
    assert.equal(formatRemaining(-5), '0:00');
    assert.equal(formatWait(30_000), 'in 30 s');
    assert.equal(formatWait(4 * 60_000), 'in 4 min');
    assert.equal(formatSiteCount(1), '1 site');
    assert.equal(formatSiteCount(14), '14 sites');
  });
});
