import { formatWait } from '../format.js';

/** @typedef {import('../state.js').SyncState} SyncState */

/**
 * Short label and tone for the sync indicator.
 * @param {SyncState} sync
 * @param {number} now
 * @returns {{ label: string, detail: string, tone: 'muted' | 'accent' | 'warn' | 'danger' }}
 */
export function describeSync(sync, now) {
  const retry = sync.nextAttemptAt > now ? ` · retrying ${formatWait(sync.nextAttemptAt - now)}` : '';
  switch (sync.status) {
    case 'connected':
      return { label: 'Synced', detail: 'Connected to the Finis app', tone: 'accent' };
    case 'connecting':
      return { label: 'Connecting', detail: 'Connecting…', tone: 'muted' };
    case 'offline':
      return { label: 'Offline', detail: `${sync.message}${retry}`, tone: 'warn' };
    case 'error':
      return { label: 'Sync error', detail: `${sync.message}${retry}`, tone: 'danger' };
    case 'unpaired':
      return { label: 'Not paired', detail: sync.message || 'Not paired', tone: 'muted' };
    default:
      return { label: 'Sync off', detail: 'Sync server coming soon', tone: 'muted' };
  }
}
