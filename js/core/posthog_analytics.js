/**
 * LongLast — Lightweight Zero-Dependency PostHog EU Product Analytics.
 * Pre-configured for EU Cloud (`https://eu.i.posthog.com`, project 426058).
 * Paste your public write-only Project API Key (`phc_...`) below from:
 *   https://eu.posthog.com/project/426058/settings/project
 *
 * SECURITY: NEVER paste a personal API key (`phx_...`) in client code!
 * Defaults: ZERO PII (anonymous device ID, scrubs sensitive keys), offline-safe.
 */

export const POSTHOG_CONFIG = {
  apiKey: '', // Paste your `phc_...` public project token here
  host: 'https://eu.i.posthog.com',
  projectId: '426058',
  appVersion: '1.0.0',
  maxEventsPerSession: 120,
};

const DISTINCT_ID_KEY = 'longlast_posthog_id_v1';
const SENSITIVE_KEY_RE = /pass|token|secret|auth|apikey|cookie|email/i;

let _distinctId = null;
let _eventsSent = 0;
let _lastScreen = null;
let _initialized = false;

export function isPersonalPostHogKey(key) {
  return String(key || '').trim().startsWith('phx_');
}

export function isPostHogConfigured(cfg = POSTHOG_CONFIG) {
  const k = String(cfg?.apiKey || '').trim();
  const h = String(cfg?.host || '').trim();
  if (!k || isPersonalPostHogKey(k)) return false;
  return k.startsWith('phc_') && k.length >= 20 && h.startsWith('https://');
}

function getStore(custom) {
  if (custom) return custom;
  try {
    if (typeof localStorage !== 'undefined') return localStorage;
  } catch { /* ignore */ }
  return null;
}

function generateAnonId() {
  try {
    if (typeof crypto !== 'undefined' && crypto.randomUUID) return crypto.randomUUID();
  } catch { /* fallback */ }
  return `ll_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
}

export function getDistinctId(customStorage = null) {
  if (_distinctId) return _distinctId;
  const store = getStore(customStorage);
  try {
    const saved = store?.getItem(DISTINCT_ID_KEY);
    if (saved) { _distinctId = saved; return saved; }
  } catch { /* ignore */ }
  const id = generateAnonId();
  _distinctId = id;
  try { store?.setItem(DISTINCT_ID_KEY, id); } catch { /* ignore */ }
  return id;
}

export function scrubProps(props) {
  if (!props || typeof props !== 'object') return {};
  const out = {};
  for (const [k, v] of Object.entries(props)) {
    if (SENSITIVE_KEY_RE.test(k)) continue;
    if (typeof v === 'string') out[k.slice(0, 48)] = v.slice(0, 120);
    else if (typeof v === 'number' || typeof v === 'boolean') out[k.slice(0, 48)] = v;
  }
  return out;
}

export function captureEvent(eventName, props = {}) {
  if (!isPostHogConfigured()) return Promise.resolve({ ok: false, skipped: true });
  if (typeof fetch !== 'function') return Promise.resolve({ ok: false, offline: true });
  if (_eventsSent >= POSTHOG_CONFIG.maxEventsPerSession) return Promise.resolve({ ok: false, rateLimited: true });
  const name = String(eventName || '').trim().slice(0, 64);
  if (!name) return Promise.resolve({ ok: false, invalid: true });
  _eventsSent++;

  const host = POSTHOG_CONFIG.host.replace(/\/+$/, '');
  const payload = {
    api_key: POSTHOG_CONFIG.apiKey.trim(),
    event: name,
    distinct_id: getDistinctId(),
    timestamp: new Date().toISOString(),
    properties: {
      app: 'longlast',
      client: 'html5',
      app_version: POSTHOG_CONFIG.appVersion,
      $process_person_profile: false,
      ...scrubProps(props),
    },
  };

  return fetch(`${host}/capture/`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
    keepalive: true,
  })
    .then((r) => ({ ok: r.ok, status: r.status }))
    .catch(() => ({ ok: false, offline: true }));
}

export function trackScreen(screenName) {
  const s = String(screenName || '');
  if (!s || s === _lastScreen) return;
  _lastScreen = s;
  captureEvent('screen_viewed', { screen: s });
}

export function initPostHog() {
  if (_initialized) return isPostHogConfigured();
  _initialized = true;
  if (!isPostHogConfigured()) return false;
  getDistinctId();
  captureEvent('game_launched', { client: 'html5' });
  return true;
}
