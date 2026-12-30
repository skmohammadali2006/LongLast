/**
 * LongLast — Lightweight Zero-Dependency Sentry Error Tracking (Envelope API).
 * Public write-only DSN (safe for client browser / Android WebView bundles).
 * Defaults: ZERO PII, release/environment tags, safe breadcrumbs, rate-limited.
 */

export const SENTRY_DSN = 'https://a826a61ba6d4430b16f77f23d0f5f473@o4512690291671040.ingest.de.sentry.io/4512690344099920';
export const SENTRY_RELEASE = 'longlast@1.0.0';

const MAX_EVENTS_PER_SESSION = 15;
const DEDUPE_MS = 3000;
const MAX_BREADCRUMBS = 25;
const SENSITIVE_KEY_RE = /pass|token|secret|auth|apikey|cookie|email/i;

let _initialized = false;
let _endpoint = null;
let _eventsSent = 0;
let _lastByKey = new Map();
let _breadcrumbs = [];
let _env = 'production';
let _tags = {};

export function parseSentryDsn(dsn = SENTRY_DSN) {
  try {
    const u = new URL(String(dsn || '').trim());
    const key = u.username;
    const projectId = u.pathname.replace(/^\/+|\/+$/g, '');
    if (!key || !projectId || u.protocol !== 'https:') return null;
    const envelopeUrl = `${u.protocol}//${u.host}/api/${projectId}/envelope/`;
    return { dsn: String(dsn).trim(), key, host: u.host, projectId, envelopeUrl };
  } catch {
    return null;
  }
}

function makeEventId() {
  try {
    if (typeof crypto !== 'undefined' && crypto.getRandomValues) {
      const b = new Uint8Array(16);
      crypto.getRandomValues(b);
      return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
    }
  } catch { /* fallback */ }
  let out = '';
  for (let i = 0; i < 32; i++) out += Math.floor(Math.random() * 16).toString(16);
  return out;
}

function scrubData(obj) {
  if (!obj || typeof obj !== 'object') return undefined;
  const clean = {};
  for (const [k, v] of Object.entries(obj)) {
    if (SENSITIVE_KEY_RE.test(k)) {
      clean[k] = '[Filtered]';
    } else if (typeof v === 'string' || typeof v === 'number' || typeof v === 'boolean' || v === null) {
      clean[k] = typeof v === 'string' ? v.slice(0, 200) : v;
    }
  }
  return Object.keys(clean).length ? clean : undefined;
}

function parseStackFrames(stack) {
  if (typeof stack !== 'string' || !stack) return [];
  const lines = stack.split('\n').slice(1, 25);
  const frames = [];
  for (const raw of lines) {
    const line = raw.trim();
    const m = line.match(/^at\s+(?:(.+?)\s+\()?(.+?):(\d+):(\d+)\)?$/);
    if (m) {
      frames.push({
        function: m[1] || '<anonymous>',
        filename: m[2],
        lineno: Number(m[3]) || 0,
        colno: Number(m[4]) || 0,
        in_app: !/node_modules|extension/i.test(m[2]),
      });
    }
  }
  // Sentry expects frames oldest -> newest
  return frames.reverse();
}

export function addBreadcrumb(category, message, level = 'info', data = null) {
  _breadcrumbs.push({
    timestamp: Math.floor(Date.now() / 1000),
    category: String(category || 'app').slice(0, 40),
    message: String(message || '').slice(0, 200),
    level,
    ...(data ? { data: scrubData(data) } : {}),
  });
  if (_breadcrumbs.length > MAX_BREADCRUMBS) _breadcrumbs.shift();
}

function sendEnvelope(event) {
  if (!_endpoint || typeof fetch !== 'function') return Promise.resolve({ ok: false, skipped: true });
  const key = `${event.level}:${event.message || event.exception?.values?.[0]?.value || ''}`.slice(0, 120);
  const now = Date.now();
  const prev = _lastByKey.get(key) || 0;
  if (_eventsSent >= MAX_EVENTS_PER_SESSION) return Promise.resolve({ ok: false, rateLimited: true });
  if (now - prev < DEDUPE_MS) return Promise.resolve({ ok: false, deduped: true });
  _lastByKey.set(key, now);
  _eventsSent++;

  const eventId = event.event_id || makeEventId();
  const header = JSON.stringify({
    event_id: eventId,
    sent_at: new Date().toISOString(),
    dsn: _endpoint.dsn,
    sdk: { name: 'longlast.js.envelope', version: '1.0.0' },
  });
  const itemHeader = JSON.stringify({ type: 'event', content_type: 'application/json' });
  const body = `${header}\n${itemHeader}\n${JSON.stringify({ ...event, event_id: eventId })}`;

  return fetch(`${_endpoint.envelopeUrl}?sentry_key=${encodeURIComponent(_endpoint.key)}&sentry_version=7`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-sentry-envelope' },
    body,
    keepalive: true,
  })
    .then((r) => ({ ok: r.ok, status: r.status, eventId }))
    .catch(() => ({ ok: false, offline: true, eventId }));
}

function buildBaseEvent(level, extra = {}) {
  return {
    timestamp: Math.floor(Date.now() / 1000),
    platform: 'javascript',
    level,
    release: SENTRY_RELEASE,
    environment: _env,
    tags: { app: 'longlast', client: 'html5', ..._tags },
    breadcrumbs: { values: _breadcrumbs.slice(-MAX_BREADCRUMBS) },
    ...(extra && typeof extra === 'object' ? { extra: scrubData(extra) } : {}),
  };
}

export function captureError(err, extra = {}) {
  const e = err instanceof Error ? err : new Error(String(err || 'Unknown error'));
  const frames = parseStackFrames(e.stack);
  const event = {
    ...buildBaseEvent('error', extra),
    message: e.message.slice(0, 500),
    exception: {
      values: [{
        type: e.name || 'Error',
        value: e.message.slice(0, 500),
        ...(frames.length ? { stacktrace: { frames } } : {}),
      }],
    },
  };
  return sendEnvelope(event);
}

export function captureMessage(message, level = 'info', extra = {}) {
  return sendEnvelope({
    ...buildBaseEvent(level, extra),
    message: String(message || '').slice(0, 500),
  });
}

export function setSentryTag(k, v) {
  if (typeof k === 'string' && !SENSITIVE_KEY_RE.test(k)) {
    _tags[k.slice(0, 32)] = String(v ?? '').slice(0, 64);
  }
}

export function initSentry(opts = {}) {
  if (_initialized) return Boolean(_endpoint);
  _endpoint = parseSentryDsn(opts.dsn || SENTRY_DSN);
  if (!_endpoint) return false;
  _initialized = true;

  if (opts.environment) {
    _env = String(opts.environment);
  } else if (typeof window !== 'undefined') {
    const h = window.location?.hostname || '';
    _env = (!h || h === 'localhost' || h === '127.0.0.1') ? 'development' : 'production';
  }

  if (typeof window !== 'undefined' && typeof window.addEventListener === 'function') {
    window.addEventListener('error', (ev) => {
      const err = ev?.error || new Error(ev?.message || 'Script error');
      captureError(err, {
        source: ev?.filename || '',
        lineno: ev?.lineno || 0,
        colno: ev?.colno || 0,
      });
    });
    window.addEventListener('unhandledrejection', (ev) => {
      const r = ev?.reason;
      const err = r instanceof Error ? r : new Error(typeof r === 'string' ? r : 'Unhandled promise rejection');
      captureError(err, { mechanism: 'unhandledrejection' });
    });
  }
  addBreadcrumb('lifecycle', 'Sentry initialized', 'info', { env: _env, release: SENTRY_RELEASE });
  return true;
}
