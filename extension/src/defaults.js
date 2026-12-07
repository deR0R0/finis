/** @typedef {'blocklist' | 'allowlist'} FilterMode */

/** @type {readonly FilterMode[]} */
export const FILTER_MODES = Object.freeze(['blocklist', 'allowlist']);

/** @type {FilterMode} */
export const DEFAULT_MODE = 'blocklist';

export const DEFAULT_BLOCKED_DOMAINS = Object.freeze([
  'youtube.com',
  'reddit.com',
  'x.com',
  'twitter.com',
  'instagram.com',
  'tiktok.com',
  'facebook.com',
  'netflix.com',
  'twitch.tv',
  'discord.com',
  'pinterest.com',
  'news.ycombinator.com',
  'hulu.com',
  'disneyplus.com',
]);

export const DEFAULT_ALLOWED_DOMAINS = Object.freeze([
  'docs.google.com',
  'drive.google.com',
  'mail.google.com',
  'calendar.google.com',
  'github.com',
  'stackoverflow.com',
  'developer.apple.com',
  'developer.mozilla.org',
  'notion.so',
  'wikipedia.org',
  'chatgpt.com',
  'claude.ai',
]);

export const FOCUS_DURATIONS_MINUTES = Object.freeze([25, 50, 90]);

/** @param {unknown} mode @returns {FilterMode} */
export function normalizeMode(mode) {
  return FILTER_MODES.includes(/** @type {FilterMode} */ (mode)) ? /** @type {FilterMode} */ (mode) : DEFAULT_MODE;
}
