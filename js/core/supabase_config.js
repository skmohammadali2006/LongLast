/**
 * LongLast — Supabase Client Configuration.
 * Paste your Supabase Project URL and public anon/publishable key below.
 * WARNING: NEVER put your `service_role` secret key in client code!
 */
export const SUPABASE_CONFIG = {
  url: '',          // e.g. 'https://xxxxxxxxxxxx.supabase.co'
  anonKey: '',      // e.g. 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...'
  appVersion: '1.0.0',
  requestTimeoutMs: 7000,
  syncDebounceMs: 1800,
};

export function isSupabaseConfigured(cfg = SUPABASE_CONFIG) {
  const url = String(cfg?.url || '').trim();
  const key = String(cfg?.anonKey || '').trim();
  return Boolean(url.startsWith('https://') && key.length >= 16 && !url.includes('YOUR-PROJECT'));
}

export function normalizeBaseUrl(url = SUPABASE_CONFIG.url) {
  return String(url || '').trim().replace(/\/+$/, '');
}
