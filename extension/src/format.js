/**
 * Formats a remaining duration as `m:ss` or `h:mm:ss`, rounding up so a
 * countdown never shows 0:00 while time is left.
 * @param {number} ms
 */
export function formatRemaining(ms) {
  const total = Math.max(0, Math.ceil(ms / 1000));
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const seconds = String(total % 60).padStart(2, '0');
  return hours > 0 ? `${hours}:${String(minutes).padStart(2, '0')}:${seconds}` : `${minutes}:${seconds}`;
}

/**
 * A short relative wait such as "in 30 s" or "in 4 min".
 * @param {number} ms
 */
export function formatWait(ms) {
  const seconds = Math.max(1, Math.round(ms / 1000));
  return seconds < 60 ? `in ${seconds} s` : `in ${Math.round(seconds / 60)} min`;
}

/** @param {number} count */
export function formatSiteCount(count) {
  return `${count} ${count === 1 ? 'site' : 'sites'}`;
}
