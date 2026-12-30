/**
 * LongLast — Supabase Client Configuration.
 * Paste your Supabase Project URL and public anon/publishable key below.
 * SECURITY: NEVER put a `service_role` or `sb_secret_` key in client code!
 */
export const SUPABASE_CONFIG = {
  url: '',          // e.g. 'https://xxxxxxxxxxxx.supabase.co'
  anonKey: '',      // e.g. 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...' or 'sb_publishable_...'
  appVersion: '1.0.0',
  requestTimeoutMs: 7000,
  syncDebounceMs: 1800,
};

function decodeJwtRole(token) {
  const parts = String(token || '').split('.');
  if (parts.length !== 3) return null;
  try {
    const b64 = parts[1].replace(/-/g, '+').replace(/_/g, '/');
    const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
    const raw = typeof atob === 'function'
      ? atob(padded)
      : (typeof Buffer !== 'undefined' ? Buffer.from(padded, 'base64').toString('utf8') : '');
    const payload = JSON.parse(raw);
    return typeof payload?.role === 'string' ? payload.role : null;
  } catch {
    return null;
  }
}

export function isSecretSupabaseKey(key) {
  const k = String(key || '').trim();
  if (!k) return false;
  if (k.startsWith('sb_secret_')) return true;
  if (decodeJwtRole(k) === 'service_role') return true;
  return false;
}

export function isValidSupabaseUrl(url) {
  const u = String(url || '').trim();
  if (!u || !u.startsWith('https://') || u.includes('YOUR-PROJECT')) return false;
  if (/[\s?#]/.test(u)) return false;
  try {
    const parsed = new URL(u);
    return parsed.protocol === 'https:' && Boolean(parsed.hostname) && parsed.hostname.includes('.');
  } catch {
    return /^https:\/\/[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}(?::\d+)?\/?$/.test(u);
  }
}

export function getConfigIssue(cfg = SUPABASE_CONFIG) {
  const url = String(cfg?.url || '').trim();
  const key = String(cfg?.anonKey || '').trim();
  if (!url && !key) return 'not_set';
  if (isSecretSupabaseKey(key)) return 'secret_key_blocked';
  if (!isValidSupabaseUrl(url)) return 'invalid_url';
  if (key.length < 16) return 'invalid_key';
  return null;
}

export function isSupabaseConfigured(cfg = SUPABASE_CONFIG) {
  return getConfigIssue(cfg) === null;
}

export function normalizeBaseUrl(url = SUPABASE_CONFIG.url) {
  return String(url || '').trim().replace(/\/+$/, '');
}
