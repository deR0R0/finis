import { normalizeDomain, normalizeDomainList } from './domains.js';

/** @typedef {import('./defaults.js').FilterMode} FilterMode */

/**
 * @typedef {object} FilterConfig
 * @property {boolean} active
 * @property {FilterMode} mode
 * @property {string[]} blockedDomains
 * @property {string[]} allowedDomains
 */

/**
 * @typedef {object} RuleOptions
 * @property {string} blockedPageUrl Absolute URL of the extension's blocked page.
 * @property {string[]} [alwaysAllowedHosts] Extra hosts that must never be blocked.
 */

export const RULE_PRIORITY = Object.freeze({ catchAll: 1, block: 2, allow: 3 });
export const RULE_IDS = Object.freeze({ block: 1, catchAll: 2, allow: 3 });
export const BASE_ALLOWED_HOSTS = Object.freeze(['localhost', '127.0.0.1']);

const WEB_URL = '^https?://.*$';
const MAIN_FRAME = ['main_frame'];

/**
 * Builds the declarativeNetRequest dynamic rules for a focus filter.
 * Rules only ever touch top-level navigations.
 * @param {FilterConfig} config
 * @param {RuleOptions} options
 * @returns {chrome.declarativeNetRequest.Rule[]}
 */
export function buildRules(config, options) {
  if (!config?.active) return [];

  const alwaysAllowed = alwaysAllowedHosts(options.alwaysAllowedHosts);
  const redirect = {
    type: 'redirect',
    redirect: { regexSubstitution: `${options.blockedPageUrl}?url=\\0` },
  };

  if (config.mode === 'allowlist') {
    const allowed = [...new Set([...normalizeDomainList(config.allowedDomains), ...alwaysAllowed])];
    return [
      {
        id: RULE_IDS.catchAll,
        priority: RULE_PRIORITY.catchAll,
        action: redirect,
        condition: { regexFilter: WEB_URL, resourceTypes: MAIN_FRAME },
      },
      {
        id: RULE_IDS.allow,
        priority: RULE_PRIORITY.allow,
        action: { type: 'allow' },
        condition: { requestDomains: allowed, resourceTypes: MAIN_FRAME },
      },
    ];
  }

  const blocked = normalizeDomainList(config.blockedDomains).filter((domain) => !alwaysAllowed.includes(domain));
  if (blocked.length === 0) return [];
  return [
    {
      id: RULE_IDS.block,
      priority: RULE_PRIORITY.block,
      action: redirect,
      condition: { regexFilter: WEB_URL, requestDomains: blocked, resourceTypes: MAIN_FRAME },
    },
  ];
}

/**
 * Hosts that stay reachable in every mode: loopback and the sync server.
 * @param {string[]} [extra]
 */
export function alwaysAllowedHosts(extra = []) {
  const hosts = extra.map((host) => normalizeDomain(host)).filter(Boolean);
  return [...new Set([...BASE_ALLOWED_HOSTS, ...hosts])];
}

/**
 * The host of the sync server URL, if it is configured and valid.
 * @param {string | undefined} serverUrl
 * @returns {string | null}
 */
export function serverHost(serverUrl) {
  if (!serverUrl) return null;
  try {
    return new URL(serverUrl).hostname || null;
  } catch {
    return null;
  }
}
