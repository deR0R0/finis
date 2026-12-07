import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { DEFAULT_ALLOWED_DOMAINS, DEFAULT_BLOCKED_DOMAINS } from '../src/defaults.js';
import { matchesDomain } from '../src/domains.js';
import { RULE_PRIORITY, alwaysAllowedHosts, buildRules, serverHost } from '../src/rules.js';

const BLOCKED_PAGE = 'chrome-extension://abcdefghijklmnop/blocked.html';
const options = { blockedPageUrl: BLOCKED_PAGE };
const ACTION_ORDER = { allow: 3, redirect: 1 };

/**
 * Evaluates rules the way declarativeNetRequest does for a main-frame request:
 * the highest priority wins, and on ties `allow` beats `redirect`.
 * @param {any[]} rules @param {string} url
 */
function outcome(rules, url) {
  const host = new URL(url).hostname;
  const matching = rules.filter(({ condition }) => {
    if (!condition.resourceTypes.includes('main_frame')) return false;
    if (condition.regexFilter && !new RegExp(condition.regexFilter).test(url)) return false;
    if (condition.requestDomains && !condition.requestDomains.some((domain) => matchesDomain(host, domain))) return false;
    return true;
  });
  matching.sort((a, b) => b.priority - a.priority || ACTION_ORDER[b.action.type] - ACTION_ORDER[a.action.type]);
  const winner = matching[0];
  if (!winner) return 'pass';
  if (winner.action.type === 'redirect') {
    const target = url.replace(new RegExp(winner.condition.regexFilter), winner.action.redirect.regexSubstitution.replace('\\0', () => '$&'));
    assert.equal(target, `${BLOCKED_PAGE}?url=${url}`);
    return 'blocked';
  }
  return winner.action.type;
}

const blocklist = { active: true, mode: 'blocklist', blockedDomains: [...DEFAULT_BLOCKED_DOMAINS], allowedDomains: [...DEFAULT_ALLOWED_DOMAINS] };
const allowlist = { ...blocklist, mode: 'allowlist' };

describe('buildRules', () => {
  it('returns no rules when no session is active', () => {
    assert.deepEqual(buildRules({ ...blocklist, active: false }, options), []);
    assert.deepEqual(buildRules({ ...allowlist, active: false }, options), []);
  });

  it('only ever targets main-frame requests', () => {
    for (const rule of [...buildRules(blocklist, options), ...buildRules(allowlist, options)]) {
      assert.deepEqual(rule.condition.resourceTypes, ['main_frame']);
    }
  });

  describe('blocklist', () => {
    it('builds one redirect rule covering every blocked domain', () => {
      const rules = buildRules(blocklist, options);
      assert.equal(rules.length, 1);
      assert.equal(rules[0].action.type, 'redirect');
      assert.deepEqual(rules[0].condition.requestDomains, [...DEFAULT_BLOCKED_DOMAINS]);
      assert.equal(rules[0].action.redirect.regexSubstitution, `${BLOCKED_PAGE}?url=\\0`);
    });

    it('blocks listed domains and their subdomains, nothing else', () => {
      const rules = buildRules(blocklist, options);
      assert.equal(outcome(rules, 'https://youtube.com/'), 'blocked');
      assert.equal(outcome(rules, 'https://www.youtube.com/watch?v=1&t=2'), 'blocked');
      assert.equal(outcome(rules, 'https://m.youtube.com/'), 'blocked');
      assert.equal(outcome(rules, 'http://old.reddit.com/r/all'), 'blocked');
      assert.equal(outcome(rules, 'https://news.ycombinator.com/'), 'blocked');
      assert.equal(outcome(rules, 'https://ycombinator.com/'), 'pass');
      assert.equal(outcome(rules, 'https://notyoutube.com/'), 'pass');
      assert.equal(outcome(rules, 'https://github.com/'), 'pass');
    });

    it('normalizes user entries before building rules', () => {
      const rules = buildRules({ ...blocklist, blockedDomains: ['https://www.Example.com/path', 'example.com', 'bad entry'] }, options);
      assert.deepEqual(rules[0].condition.requestDomains, ['example.com']);
    });

    it('returns no rules for an empty list and never blocks always-allowed hosts', () => {
      assert.deepEqual(buildRules({ ...blocklist, blockedDomains: [] }, options), []);
      const rules = buildRules({ ...blocklist, blockedDomains: ['sync.finis.test', 'x.com'] }, { ...options, alwaysAllowedHosts: ['sync.finis.test'] });
      assert.deepEqual(rules[0].condition.requestDomains, ['x.com']);
    });
  });

  describe('allowlist', () => {
    const rules = buildRules(allowlist, { ...options, alwaysAllowedHosts: [serverHost('https://sync.finis.test:8443/api')] });

    it('pairs a low-priority catch-all redirect with higher-priority allow rules', () => {
      const catchAll = rules.find((rule) => rule.action.type === 'redirect');
      const allow = rules.find((rule) => rule.action.type === 'allow');
      assert.ok(catchAll && allow);
      assert.equal(catchAll.priority, RULE_PRIORITY.catchAll);
      assert.ok(allow.priority > catchAll.priority);
      assert.equal(catchAll.condition.requestDomains, undefined);
      assert.match('https://anything.example/', new RegExp(catchAll.condition.regexFilter));
    });

    it('allows listed domains and subdomains, blocks everything else', () => {
      assert.equal(outcome(rules, 'https://github.com/apple/swift'), 'allow');
      assert.equal(outcome(rules, 'https://gist.github.com/'), 'allow');
      assert.equal(outcome(rules, 'https://en.wikipedia.org/wiki/Mars'), 'allow');
      assert.equal(outcome(rules, 'https://docs.google.com/document/d/1'), 'allow');
      assert.equal(outcome(rules, 'https://www.google.com/'), 'blocked');
      assert.equal(outcome(rules, 'https://youtube.com/'), 'blocked');
      assert.equal(outcome(rules, 'http://example.org/'), 'blocked');
    });

    it('always allows loopback, the sync server and extension pages', () => {
      assert.equal(outcome(rules, 'http://localhost:3000/'), 'allow');
      assert.equal(outcome(rules, 'http://127.0.0.1:8080/health'), 'allow');
      assert.equal(outcome(rules, 'https://sync.finis.test:8443/v1/health'), 'allow');
      const catchAll = rules.find((rule) => rule.action.type === 'redirect');
      assert.doesNotMatch(`${BLOCKED_PAGE}?url=https://x.com/`, new RegExp(catchAll.condition.regexFilter));
      assert.doesNotMatch('chrome-extension://abcdefghijklmnop/options.html', new RegExp(catchAll.condition.regexFilter));
    });

    it('still allows the always-allowed hosts with an empty allowlist', () => {
      const empty = buildRules({ ...allowlist, allowedDomains: [] }, options);
      assert.equal(empty.length, 2);
      assert.equal(outcome(empty, 'http://localhost/'), 'allow');
      assert.equal(outcome(empty, 'https://github.com/'), 'blocked');
    });
  });

  it('uses unique rule ids', () => {
    for (const rules of [buildRules(blocklist, options), buildRules(allowlist, options)]) {
      assert.equal(new Set(rules.map((rule) => rule.id)).size, rules.length);
    }
  });
});

describe('always-allowed hosts', () => {
  it('includes loopback and normalizes extras', () => {
    assert.deepEqual(alwaysAllowedHosts(['https://Sync.Finis.test/', 'garbage host']), ['localhost', '127.0.0.1', 'sync.finis.test']);
  });

  it('derives the server host from its URL', () => {
    assert.equal(serverHost('https://sync.finis.test:8443/api'), 'sync.finis.test');
    assert.equal(serverHost(''), null);
    assert.equal(serverHost('not a url'), null);
  });
});
