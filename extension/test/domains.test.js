import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { hostOf, matchesDomain, normalizeDomain, normalizeDomainList } from '../src/domains.js';

describe('normalizeDomain', () => {
  it('strips scheme, www, path, query, port and case', () => {
    assert.equal(normalizeDomain('https://www.YouTube.com/watch?v=1#t=2'), 'youtube.com');
    assert.equal(normalizeDomain('  Reddit.com:443/r/swift '), 'reddit.com');
    assert.equal(normalizeDomain('http://user:pass@news.ycombinator.com/item'), 'news.ycombinator.com');
    assert.equal(normalizeDomain('example.com.'), 'example.com');
    assert.equal(normalizeDomain('*.twitch.tv'), 'twitch.tv');
  });

  it('keeps meaningful subdomains', () => {
    assert.equal(normalizeDomain('mail.google.com'), 'mail.google.com');
    assert.equal(normalizeDomain('www2.example.com'), 'www2.example.com');
  });

  it('converts internationalized names to punycode', () => {
    assert.equal(normalizeDomain('bücher.de'), 'xn--bcher-kva.de');
  });

  it('accepts IPv4 addresses', () => {
    assert.equal(normalizeDomain('http://192.168.1.10:8080/'), '192.168.1.10');
  });

  it('rejects invalid input', () => {
    for (const input of ['', '   ', 'localhost', 'not a domain', 'exa_mple.com', '-bad.com', 'bad-.com', 'a..b', '1.2.3', 42, null, undefined]) {
      assert.equal(normalizeDomain(input), null, String(input));
    }
    assert.equal(normalizeDomain(`${'a'.repeat(64)}.com`), null);
  });
});

describe('normalizeDomainList', () => {
  it('normalizes, drops invalid entries and dedupes in order', () => {
    assert.deepEqual(normalizeDomainList(['https://x.com', 'X.com', 'www.x.com/home', 'nope', 'github.com']), ['x.com', 'github.com']);
  });

  it('treats non-arrays as empty', () => {
    assert.deepEqual(normalizeDomainList(undefined), []);
    assert.deepEqual(normalizeDomainList('youtube.com'), []);
  });
});

describe('matchesDomain', () => {
  it('matches the domain and its subdomains only', () => {
    assert.ok(matchesDomain('youtube.com', 'youtube.com'));
    assert.ok(matchesDomain('m.youtube.com', 'youtube.com'));
    assert.ok(!matchesDomain('notyoutube.com', 'youtube.com'));
    assert.ok(!matchesDomain('youtube.com', 'm.youtube.com'));
  });
});

describe('hostOf', () => {
  it('returns the normalized host of web URLs only', () => {
    assert.equal(hostOf('https://www.reddit.com/r/all'), 'reddit.com');
    assert.equal(hostOf('chrome://extensions'), null);
    assert.equal(hostOf('not a url'), null);
    assert.equal(hostOf(undefined), null);
  });
});
