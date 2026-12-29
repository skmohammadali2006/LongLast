/**
 * LongLast In-Game Auto-Update Checker (itch.io Wharf API)
 * Safe offline-first design:
 *  - Short 4-second timeout via AbortController.
 *  - Fails silently offline or before ITCH_TARGET is configured.
 *  - Never blocks gameplay or locks out offline players.
 */

export const CURRENT_VERSION = '1.0.0';
export const ITCH_TARGET = ''; // Set to 'yourname/longlast' (must match your `butler push` target)
export const ITCH_CHANNEL = 'android';
export const ITCH_GAME_URL = 'https://itch.io'; // Set to 'https://yourname.itch.io/longlast'
export const TIMEOUT_MS = 4000;

function parseSemver(v) {
  if (typeof v !== 'string') return null;
  const m = v.trim().match(/^v?(\d+)\.(\d+)(?:\.(\d+))?/i);
  if (!m) return null;
  return [Number(m[1]) || 0, Number(m[2]) || 0, Number(m[3]) || 0];
}

export function compareVersions(a, b) {
  const pa = parseSemver(a);
  const pb = parseSemver(b);
  if (!pa || !pb) return 0;
  for (let i = 0; i < 3; i++) {
    if (pa[i] > pb[i]) return 1;
    if (pa[i] < pb[i]) return -1;
  }
  return 0;
}

export function isNewerVersion(latest, current = CURRENT_VERSION) {
  if (!latest || typeof latest !== 'string') return false;
  return compareVersions(latest, current) > 0;
}

export function buildCheckUrl(target = ITCH_TARGET, channel = ITCH_CHANNEL) {
  if (!target || typeof target !== 'string' || target.includes('YOUR_')) return null;
  return `https://api.itch.io/wharf/latest?target=${encodeURIComponent(target)}&channel_name=${encodeURIComponent(channel)}`;
}

export async function checkForUpdate(opts = {}) {
  const url = opts.url || buildCheckUrl(opts.target, opts.channel);
  if (!url || typeof fetch !== 'function') return null;
  if (typeof navigator !== 'undefined' && navigator.onLine === false) return null;

  const ctrl = typeof AbortController === 'function' ? new AbortController() : null;
  const timer = ctrl ? setTimeout(() => ctrl.abort(), opts.timeoutMs || TIMEOUT_MS) : null;
  try {
    const res = await fetch(url, {
      method: 'GET',
      cache: 'no-store',
      signal: ctrl ? ctrl.signal : undefined,
    });
    if (!res.ok) return null;
    const data = await res.json();
    const latest = typeof data?.latest === 'string' ? data.latest.trim() : '';
    if (latest && isNewerVersion(latest, opts.currentVersion || CURRENT_VERSION)) {
      return {
        current: opts.currentVersion || CURRENT_VERSION,
        latest,
        url: opts.gameUrl || ITCH_GAME_URL,
      };
    }
    return null;
  } catch {
    return null;
  } finally {
    if (timer) clearTimeout(timer);
  }
}
