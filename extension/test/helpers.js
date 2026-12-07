import { createStore } from '../src/state.js';

/** An in-memory stand-in for `chrome.storage.local`. */
export function memoryStore(initial = {}) {
  const data = structuredClone(initial);
  const area = {
    /** @param {string[]} keys */
    async get(keys) {
      return Object.fromEntries(keys.filter((key) => key in data).map((key) => [key, structuredClone(data[key])]));
    },
    /** @param {Record<string, unknown>} items */
    async set(items) {
      Object.assign(data, structuredClone(items));
    },
  };
  return { store: createStore(area), data };
}

/**
 * A scripted `fetch`: each call shifts the next handler and records the request.
 * @param {((url: string, init: RequestInit) => Response | Promise<Response>)[]} handlers
 */
export function mockFetch(handlers) {
  /** @type {{ url: string, init: RequestInit, headers: Record<string, string> }[]} */
  const calls = [];
  const fetch = async (/** @type {string} */ url, /** @type {RequestInit} */ init = {}) => {
    calls.push({ url, init, headers: /** @type {Record<string, string>} */ (init.headers ?? {}) });
    const handler = handlers.shift();
    if (!handler) throw new Error(`Unexpected request: ${init.method ?? 'GET'} ${url}`);
    return handler(url, init);
  };
  return { fetch, calls };
}

/** @param {unknown} body @param {{ status?: number, etag?: string, headers?: Record<string, string> }} [options] */
export function json(body, { status = 200, etag, headers = {} } = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json', ...(etag ? { ETag: etag } : {}), ...headers },
  });
}

/** @param {string} etag */
export function notModified(etag) {
  return new Response(null, { status: 304, headers: { ETag: etag } });
}
