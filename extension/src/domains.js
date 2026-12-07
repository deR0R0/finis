const SCHEME = /^[a-z][a-z0-9+.-]*:\/\//;
const LABEL = /^(?!-)[a-z0-9-]{1,63}(?<!-)$/;
const IPV4 = /^(25[0-5]|2[0-4]\d|1?\d?\d)(\.(25[0-5]|2[0-4]\d|1?\d?\d)){3}$/;

/**
 * Turns user input such as "https://www.YouTube.com/watch?v=1" into a bare,
 * lowercase host ("youtube.com"). Returns null when the input is not a domain.
 * @param {unknown} input
 * @returns {string | null}
 */
export function normalizeDomain(input) {
  if (typeof input !== 'string') return null;
  let host = input.trim().toLowerCase().replace(SCHEME, '');
  host = host.split(/[/?#]/, 1)[0];
  host = host.slice(host.lastIndexOf('@') + 1);
  host = host.replace(/:\d*$/, '').replace(/^\*\./, '').replace(/\.$/, '');
  if (!host || host.length > 253) return null;
  if (IPV4.test(host)) return host;

  let ascii;
  try {
    ascii = new URL(`http://${host}`).hostname;
  } catch {
    return null;
  }
  ascii = ascii.replace(/^www\./, '');

  const labels = ascii.split('.');
  if (labels.length < 2 || !labels.every((label) => LABEL.test(label))) return null;
  if (/^\d+$/.test(labels.at(-1))) return null;
  return ascii;
}

/**
 * Normalizes, validates and dedupes a list of domains, preserving order.
 * @param {unknown} list
 * @returns {string[]}
 */
export function normalizeDomainList(list) {
  if (!Array.isArray(list)) return [];
  const seen = new Set();
  for (const entry of list) {
    const domain = normalizeDomain(entry);
    if (domain) seen.add(domain);
  }
  return [...seen];
}

/**
 * Whether `host` is `domain` or one of its subdomains.
 * @param {string} host
 * @param {string} domain
 */
export function matchesDomain(host, domain) {
  return host === domain || host.endsWith(`.${domain}`);
}

/**
 * The normalized host of a URL, or null for non-web URLs.
 * @param {string | undefined} url
 * @returns {string | null}
 */
export function hostOf(url) {
  if (!url) return null;
  try {
    const parsed = new URL(url);
    if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') return null;
    return normalizeDomain(parsed.hostname);
  } catch {
    return null;
  }
}
