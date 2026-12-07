import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { DEFAULT_ALLOWED_DOMAINS, DEFAULT_BLOCKED_DOMAINS, DEFAULT_MODE, FOCUS_DURATIONS_MINUTES, normalizeMode } from '../src/defaults.js';
import { normalizeDomainList } from '../src/domains.js';

describe('defaults', () => {
  it('ships the agreed blocklist', () => {
    assert.deepEqual(DEFAULT_BLOCKED_DOMAINS, [
      'youtube.com', 'reddit.com', 'x.com', 'twitter.com', 'instagram.com', 'tiktok.com', 'facebook.com',
      'netflix.com', 'twitch.tv', 'discord.com', 'pinterest.com', 'news.ycombinator.com', 'hulu.com', 'disneyplus.com',
    ]);
  });

  it('ships the agreed allowlist', () => {
    assert.deepEqual(DEFAULT_ALLOWED_DOMAINS, [
      'docs.google.com', 'drive.google.com', 'mail.google.com', 'calendar.google.com', 'github.com', 'stackoverflow.com',
      'developer.apple.com', 'developer.mozilla.org', 'notion.so', 'wikipedia.org', 'chatgpt.com', 'claude.ai',
    ]);
  });

  it('lists are already normalized and frozen', () => {
    assert.deepEqual(normalizeDomainList(DEFAULT_BLOCKED_DOMAINS), [...DEFAULT_BLOCKED_DOMAINS]);
    assert.deepEqual(normalizeDomainList(DEFAULT_ALLOWED_DOMAINS), [...DEFAULT_ALLOWED_DOMAINS]);
    assert.ok(Object.isFrozen(DEFAULT_BLOCKED_DOMAINS) && Object.isFrozen(DEFAULT_ALLOWED_DOMAINS));
  });

  it('defaults to blocklist mode and offers 25/50/90 minutes', () => {
    assert.equal(DEFAULT_MODE, 'blocklist');
    assert.equal(normalizeMode('allowlist'), 'allowlist');
    assert.equal(normalizeMode('bogus'), 'blocklist');
    assert.deepEqual(FOCUS_DURATIONS_MINUTES, [25, 50, 90]);
  });
});
