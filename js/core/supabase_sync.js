/**
 * LongLast — Hardened Zero-Dependency Supabase Auth & Full Cloud Sync Engine.
 * Fixes:
 *  - Blocks service_role / sb_secret_ keys at runtime
 *  - Strict UUID validation before PostgREST query interpolation
 *  - Minimal session storage (access_token, refresh_token, expires_at, user.{id,email})
 *  - Per-user dirty flag & lastSyncAt isolation (prevents cross-account overwrite)
 *  - Single-flight refresh token deduplication + automatic 401 refresh-and-retry
 *  - Trailing re-run when pushFullSnapshot is called while already in-flight
 *  - Safe ISO timestamp normalization (never throws RangeError on legacy dates)
 *  - Full error checks on all 3 pull endpoints (never wipes local reports on error)
 *  - Conflict-safe battle report merge (dedupe by id, newest-first, capped at 60)
 *  - Auto-retry queued offline changes on boot & browser `online` events
 */
import { SUPABASE_CONFIG, isSupabaseConfigured, getConfigIssue, normalizeBaseUrl } from './supabase_config.js';

const SESSION_KEY = 'longlast_supabase_session_v1';
const GATE_KEY = 'longlast_auth_gate_done_v1';
const DIRTY_KEY = 'longlast_sync_dirty_v1';
const LAST_SYNC_KEY = 'longlast_last_sync_at_v1';
const DATA_OWNER_KEY = 'longlast_data_owner_v1';
const WALLET_BASELINE_KEY = 'longlast_wallet_baseline_v1';
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;

let _session = null;
let _sessionEpoch = 0;
let _status = isSupabaseConfigured() ? 'signed_out' : 'unconfigured';
let _lastError = '';
let _lastSyncAt = null;
let _syncTimer = null;
let _inFlight = false;
let _rerunRequested = false;
let _refreshPromise = null;
let _snapshotProvider = null;
let _listeners = new Set();

function getStore(custom) {
  if (custom) return custom;
  try {
    if (typeof localStorage !== 'undefined') return localStorage;
  } catch { /* ignore */ }
  return null;
}

export function isValidUuid(id) {
  return UUID_RE.test(String(id || ''));
}

export function sanitizeUsername(raw, fallback = 'Forgemaster') {
  const cleaned = String(raw || '').replace(/[\u0000-\u001F\u007F]/g, '').trim().slice(0, 18);
  return cleaned || fallback;
}

export function toSafeIso(val, fallbackIso = new Date().toISOString()) {
  if (val === null || val === undefined || val === '') return fallbackIso;
  try {
    if (typeof val === 'number') {
      if (!Number.isFinite(val) || val <= 0) return fallbackIso;
      const ms = val < 1e12 ? val * 1000 : val;
      const d = new Date(ms);
      return Number.isNaN(d.getTime()) ? fallbackIso : d.toISOString();
    }
    const d = new Date(String(val));
    return Number.isNaN(d.getTime()) ? fallbackIso : d.toISOString();
  } catch {
    return fallbackIso;
  }
}

export function formatConfigError(cfg = SUPABASE_CONFIG) {
  const issue = getConfigIssue(cfg);
  if (issue === 'secret_key_blocked') return 'SECURITY BLOCK: Never use a service_role or sb_secret_ key in client code! Use the public anon/publishable key.';
  if (issue === 'invalid_url') return 'Invalid server URL.';
  if (issue === 'invalid_key') return 'Invalid API key.';
  return 'Service unavailable right now. Please try again later.';
}

function minimalSession(raw) {
  if (!raw?.access_token || !raw?.user?.id || !isValidUuid(raw.user.id)) return null;
  const nowSec = Math.floor(Date.now() / 1000);
  const exp = Number(raw.expires_at);
  const expiresAt = Number.isFinite(exp) && exp > 0 ? exp : nowSec + (Number(raw.expires_in) || 3600);
  return {
    access_token: String(raw.access_token),
    refresh_token: raw.refresh_token ? String(raw.refresh_token) : '',
    expires_at: expiresAt,
    user: {
      id: String(raw.user.id),
      email: raw.user.email ? String(raw.user.email) : '',
    },
  };
}

function emitStatus() {
  const snap = getSyncStatus();
  for (const fn of _listeners) {
    try { fn(snap); } catch { /* ignore */ }
  }
}

export function onSyncStatusChange(fn) {
  if (typeof fn === 'function') _listeners.add(fn);
  return () => _listeners.delete(fn);
}

export function registerSnapshotProvider(fn) {
  _snapshotProvider = typeof fn === 'function' ? fn : null;
}

function getOwnerMeta(store, key) {
  try {
    const raw = store?.getItem(key);
    if (!raw) return null;
    const p = JSON.parse(raw);
    return p && typeof p === 'object' ? p : null;
  } catch { return null; }
}

function saveSession(rawSession) {
  _session = minimalSession(rawSession);
  const store = getStore();
  if (!store) return;
  try {
    if (_session) store.setItem(SESSION_KEY, JSON.stringify(_session));
    else store.removeItem(SESSION_KEY);
  } catch { /* ignore */ }
}

export function getDataOwner(customStorage = null) {
  const store = getStore(customStorage);
  try { return store?.getItem(DATA_OWNER_KEY) || 'guest'; } catch { return 'guest'; }
}

export function setDataOwner(owner = 'guest', customStorage = null) {
  const store = getStore(customStorage);
  if (!store) return;
  try { store.setItem(DATA_OWNER_KEY, String(owner || 'guest')); } catch { /* ignore */ }
}

export function clearCloudOwnedLocalCache(customStorage = null) {
  const store = getStore(customStorage);
  if (!store) return;
  const keys = [
    'fateforge_meta_v2',
    'fateforge_save_v2',
    'fateforge_save_v2_backup',
    'fateforge_slot_1_v2',
    'fateforge_slot_1_v2_bak',
    'fateforge_slot_2_v2',
    'fateforge_slot_2_v2_bak',
    'fateforge_slot_3_v2',
    'fateforge_slot_3_v2_bak',
    'fateforge_custom_heroes_v1',
    'fateforge_battle_reports_v1',
    'fateforge_bug_reports_v1',
  ];
  for (const k of keys) {
    try { store.removeItem(k); } catch { /* ignore */ }
  }
  setDataOwner('guest', store);
}

export function isGuestOwnedData(customStorage = null) {
  const owner = getDataOwner(customStorage);
  return !owner || owner === 'guest';
}

export function canMigrateLocalToUser(userId, customStorage = null) {
  const owner = getDataOwner(customStorage);
  return !owner || owner === 'guest' || owner === userId;
}

export function isAuthGateDone(customStorage = null) {
  const store = getStore(customStorage);
  if (!store) return false;
  try {
    return store.getItem(GATE_KEY) === '1' || Boolean(_session);
  } catch { return false; }
}

export function markAuthGateDone(mode = 'signed_in', customStorage = null) {
  const store = getStore(customStorage);
  if (!store) return;
  try {
    store.setItem(GATE_KEY, '1');
    store.setItem(`${GATE_KEY}_mode`, String(mode));
  } catch { /* ignore */ }
}

export function isDirty(customStorage = null, forUserId = _session?.user?.id || '') {
  const store = getStore(customStorage);
  if (!store) return false;
  const meta = getOwnerMeta(store, DIRTY_KEY);
  if (!meta?.dirty) return false;
  // Isolate dirty flag per user so User B never pushes User A's stale offline queue!
  if (meta.userId && forUserId && meta.userId !== forUserId) return false;
  return true;
}

export function setDirty(flag, customStorage = null, forUserId = _session?.user?.id || '') {
  const store = getStore(customStorage);
  if (!store) return;
  try {
    if (flag) store.setItem(DIRTY_KEY, JSON.stringify({ dirty: true, userId: String(forUserId || ''), at: Date.now() }));
    else store.removeItem(DIRTY_KEY);
  } catch { /* ignore */ }
}

function recordLastSync(iso, userId = _session?.user?.id || '') {
  _lastSyncAt = iso;
  const store = getStore();
  if (!store) return;
  try { store.setItem(LAST_SYNC_KEY, JSON.stringify({ at: iso, userId: String(userId || '') })); } catch { /* ignore */ }
}

function readWalletBaseline(userId = _session?.user?.id || '') {
  const store = getStore();
  if (!store) return null;
  try {
    const raw = store.getItem(WALLET_BASELINE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (!parsed || parsed.userId !== String(userId || '')) return null;
    const values = [parsed.embers, parsed.bankedGems, parsed.bankedCoins].map(Number);
    if (!values.every(Number.isFinite)) return null;
    return { embers: values[0], bankedGems: values[1], bankedCoins: values[2] };
  } catch { return null; }
}

function saveWalletBaseline(userId, wallet) {
  const store = getStore();
  if (!store || !userId || !wallet) return;
  const values = [wallet.embers, wallet.bankedGems, wallet.bankedCoins].map(Number);
  if (!values.every(Number.isFinite)) return;
  try {
    store.setItem(WALLET_BASELINE_KEY, JSON.stringify({
      userId: String(userId), embers: values[0], bankedGems: values[1], bankedCoins: values[2], at: Date.now(),
    }));
  } catch { /* ignore */ }
}

function loadPersisted() {
  const store = getStore();
  if (!store) return;
  try {
    const raw = store.getItem(SESSION_KEY);
    if (raw) _session = minimalSession(JSON.parse(raw));
  } catch { _session = null; }
  const ls = getOwnerMeta(store, LAST_SYNC_KEY);
  _lastSyncAt = (ls && (!ls.userId || ls.userId === _session?.user?.id)) ? ls.at : null;
  if (!isSupabaseConfigured()) _status = 'unconfigured';
  else if (_session) _status = isDirty(store, _session.user.id) ? 'pending' : 'synced';
  else _status = 'signed_out';
}

export function getCloudSession() { return _session; }
export function getCloudUser() { return _session?.user || null; }
export function isCloudSignedIn() { return Boolean(_session?.access_token && isValidUuid(_session?.user?.id)); }

export function getSyncStatus() {
  const issue = getConfigIssue();
  return {
    configured: issue === null,
    configIssue: issue,
    signedIn: isCloudSignedIn(),
    email: _session?.user?.email || '',
    userId: _session?.user?.id || '',
    status: _status,
    dirty: isDirty(),
    lastError: _lastError,
    lastSyncAt: _lastSyncAt,
  };
}

function buildHeaders(extra = {}, useAuth = true) {
  const h = {
    apikey: SUPABASE_CONFIG.anonKey,
    'Content-Type': 'application/json',
    ...extra,
  };
  if (useAuth && _session?.access_token) {
    h.Authorization = `Bearer ${_session.access_token}`;
  }
  return h;
}

async function sbFetch(path, opts = {}) {
  if (!isSupabaseConfigured()) {
    return { ok: false, offline: false, status: 0, error: formatConfigError() };
  }
  if (typeof fetch !== 'function') {
    return { ok: false, offline: true, status: 0, error: 'Network unavailable.' };
  }
  const base = normalizeBaseUrl();
  if (!base.startsWith('https://')) {
    return { ok: false, offline: false, status: 0, error: 'Insecure URL blocked.' };
  }
  const url = `${base}${path}`;
  const ctrl = typeof AbortController === 'function' ? new AbortController() : null;
  const timer = ctrl ? setTimeout(() => ctrl.abort(), opts.timeoutMs || SUPABASE_CONFIG.requestTimeoutMs) : null;
  try {
    const res = await fetch(url, {
      method: opts.method || 'GET',
      headers: buildHeaders(opts.headers, opts.useAuth !== false),
      body: opts.body !== undefined ? JSON.stringify(opts.body) : undefined,
      signal: ctrl?.signal,
    });
    const text = await res.text();
    let data = null;
    try { data = text ? JSON.parse(text) : null; } catch { data = null; }
    if (!res.ok) {
      const msg = data?.msg || data?.error_description || data?.message || data?.error || `HTTP ${res.status}`;
      return { ok: false, status: res.status, data, error: String(msg) };
    }
    return { ok: true, status: res.status, data };
  } catch (err) {
    return { ok: false, offline: true, status: 0, error: err?.name === 'AbortError' ? 'Request timed out (offline?).' : 'Cannot reach Supabase server.' };
  } finally {
    if (timer) clearTimeout(timer);
  }
}

async function sbAuthFetch(path, opts = {}) {
  const ok = await ensureValidToken();
  if (!ok) return { ok: false, status: 401, error: 'Session expired. Please sign in again.' };
  const first = await sbFetch(path, opts);
  if (first.status === 401 && _session?.refresh_token) {
    const ref = await refreshCloudSession();
    if (ref.ok) return sbFetch(path, opts);
  }
  return first;
}

function isTokenExpiringSoon() {
  if (!_session?.expires_at) return false;
  return (Date.now() / 1000) >= (_session.expires_at - 90);
}

export async function refreshCloudSession() {
  if (_refreshPromise) return _refreshPromise;
  if (!_session?.refresh_token) return { ok: false, error: 'No refresh token.' };
  const epoch = _sessionEpoch;
  _refreshPromise = (async () => {
    const res = await sbFetch('/auth/v1/token?grant_type=refresh_token', {
      method: 'POST',
      useAuth: false,
      body: { refresh_token: _session.refresh_token },
    });
    if (epoch !== _sessionEpoch) return { ok: false, error: 'Session changed.' };
    if (!res.ok || !res.data?.access_token) {
      if (res.status === 400 || res.status === 401) {
        saveSession(null);
        _status = 'signed_out';
        emitStatus();
      }
      return { ok: false, error: res.error || 'Session expired.' };
    }
    saveSession(res.data);
    return { ok: true, session: _session };
  })().finally(() => { _refreshPromise = null; });
  return _refreshPromise;
}

async function ensureValidToken() {
  if (!isCloudSignedIn()) return false;
  if (isTokenExpiringSoon()) {
    const r = await refreshCloudSession();
    return r.ok;
  }
  return true;
}

export async function cloudSignUp(email, password, username = '') {
  const cleanEmail = String(email || '').trim().toLowerCase();
  const cleanPw = String(password || '');
  const cleanName = sanitizeUsername(username, cleanEmail.split('@')[0] || 'Forgemaster');
  if (!EMAIL_RE.test(cleanEmail)) return { ok: false, error: 'Enter a valid email address.' };
  if (cleanPw.length < 6 || cleanPw.length > 128) return { ok: false, error: 'Password must be 6–128 characters.' };
  if (!isSupabaseConfigured()) return { ok: false, error: formatConfigError() };

  const res = await sbFetch('/auth/v1/signup', {
    method: 'POST',
    useAuth: false,
    body: { email: cleanEmail, password: cleanPw, data: { username: cleanName } },
  });
  if (!res.ok) return { ok: false, error: res.error };
  if (res.data?.access_token) {
    const saved = minimalSession(res.data);
    if (!saved) return { ok: false, error: 'Invalid session returned by server.' };
    // Prevent leaking another signed-in cloud user's local cache into this new account!
    if (!canMigrateLocalToUser(saved.user.id)) clearCloudOwnedLocalCache();
    _sessionEpoch++;
    setDirty(false);
    saveSession(saved);
    setDataOwner(saved.user.id);
    markAuthGateDone('signed_in');
    _lastSyncAt = null;
    _status = 'synced';
    _lastError = '';
    emitStatus();
    return { ok: true, session: _session, user: _session.user, needsConfirmation: false };
  }
  return {
    ok: true,
    session: null,
    user: res.data?.user || null,
    needsConfirmation: true,
    message: 'Account created! Please check your email to confirm, then sign in.',
  };
}

export async function cloudSignIn(email, password) {
  const cleanEmail = String(email || '').trim().toLowerCase();
  const cleanPw = String(password || '');
  if (!EMAIL_RE.test(cleanEmail)) return { ok: false, error: 'Enter a valid email address.' };
  if (!cleanPw || cleanPw.length > 128) return { ok: false, error: 'Enter your password.' };
  if (!isSupabaseConfigured()) return { ok: false, error: formatConfigError() };

  const res = await sbFetch('/auth/v1/token?grant_type=password', {
    method: 'POST',
    useAuth: false,
    body: { email: cleanEmail, password: cleanPw },
  });
  if (!res.ok || !res.data?.access_token) return { ok: false, error: res.error || 'Invalid email or password.' };
  const saved = minimalSession(res.data);
  if (!saved) return { ok: false, error: 'Invalid session returned by server.' };
  // Clear previous user's dirty queue & prevent cross-account cache bleed!
  if (_session?.user?.id !== saved.user.id) {
    if (!canMigrateLocalToUser(saved.user.id)) clearCloudOwnedLocalCache();
    setDirty(false);
    _lastSyncAt = null;
  }
  _sessionEpoch++;
  saveSession(saved);
  setDataOwner(saved.user.id);
  markAuthGateDone('signed_in');
  _status = 'synced';
  _lastError = '';
  emitStatus();
  return { ok: true, session: _session, user: _session.user };
}

export async function cloudSignOut({ clearLocal = false } = {}) {
  if (_syncTimer) { clearTimeout(_syncTimer); _syncTimer = null; }
  _rerunRequested = false;
  // Best-effort flush of dirty changes before signing out so User A never loses progress!
  if (_session?.access_token && isSupabaseConfigured() && isDirty() && _snapshotProvider) {
    try { await pushFullSnapshot(_snapshotProvider(), { silent: true }); } catch { /* ignore */ }
  }
  _sessionEpoch++;
  if (_session?.access_token && isSupabaseConfigured()) {
    await sbFetch('/auth/v1/logout', { method: 'POST' }).catch(() => {});
  }
  saveSession(null);
  setDirty(false);
  _lastSyncAt = null;
  const store = getStore();
  try { store?.removeItem(LAST_SYNC_KEY); } catch { /* ignore */ }
  if (clearLocal) clearCloudOwnedLocalCache(store);
  else setDataOwner('guest', store);
  _status = isSupabaseConfigured() ? 'signed_out' : 'unconfigured';
  _lastError = '';
  emitStatus();
  return { ok: true };
}

export async function cloudResetPassword(email) {
  const cleanEmail = String(email || '').trim().toLowerCase();
  if (!EMAIL_RE.test(cleanEmail)) return { ok: false, error: 'Enter a valid account email first.' };
  if (!isSupabaseConfigured()) return { ok: false, error: formatConfigError() };
  const res = await sbFetch('/auth/v1/recover', {
    method: 'POST',
    useAuth: false,
    body: { email: cleanEmail },
  });
  return res.ok ? { ok: true } : { ok: false, error: res.error };
}

export async function submitDeletionRequest(reason = 'other', details = '', username = '') {
  if (!isCloudSignedIn()) return { ok: false, error: 'Please sign in first.' };
  const allowed = new Set(['privacy', 'switching_account', 'taking_break', 'bugs', 'other']);
  const rKey = allowed.has(String(reason).toLowerCase()) ? String(reason).toLowerCase() : 'other';
  const cleanDetails = String(details || '').replace(/[\u0000-\u001F\u007F]/g, ' ').trim().slice(0, 1000);
  const rid = `del_${Date.now()}_${Math.floor(Math.random() * 1e6).toString(36)}`;
  const row = {
    id: rid,
    user_id: _session.user.id,
    email: String(_session.user.email || '').slice(0, 120),
    username: sanitizeUsername(username, 'Forgemaster'),
    reason: rKey,
    details: cleanDetails,
    status: 'pending',
  };
  const res = await sbFetch('/rest/v1/account_deletion_requests', {
    method: 'POST',
    useAuth: true,
    headers: { Prefer: 'return=minimal' },
    body: row,
  });
  if (res.ok) return { ok: true, id: rid };
  if (res.status === 404) return { ok: false, error: 'Deletion table missing. Run latest schema.sql in Supabase.' };
  return { ok: false, error: res.error || 'Could not submit deletion request.' };
}

function readJsonLocal(store, key, fallback) {
  try {
    const raw = store?.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch { return fallback; }
}

/** Deduplicate battle reports by `id`, sort newest-first, cap at 60. */
export function mergeBattleReports(primary = [], secondary = []) {
  const byId = new Map();
  for (const src of [secondary, primary]) {
    if (!Array.isArray(src)) continue;
    for (const r of src) {
      if (!r || typeof r !== 'object') continue;
      const id = String(r.id || '').trim();
      if (!id) continue;
      byId.set(id, { ...r, id });
    }
  }
  return Array.from(byId.values())
    .sort((a, b) => Date.parse(toSafeIso(b.savedAt, '1970-01-01T00:00:00.000Z')) - Date.parse(toSafeIso(a.savedAt, '1970-01-01T00:00:00.000Z')))
    .slice(0, 60);
}

/** Collect EVERY single persistent local game record for full cross-device backup! */
export function buildFullLocalSnapshot(extra = {}, customStorage = null) {
  const store = getStore(customStorage);
  const saveSlots = {};
  if (store) {
    saveSlots.active = readJsonLocal(store, 'fateforge_save_v2', null);
    saveSlots.slot1 = readJsonLocal(store, 'fateforge_slot_1_v2', null);
    saveSlots.slot2 = readJsonLocal(store, 'fateforge_slot_2_v2', null);
    saveSlots.slot3 = readJsonLocal(store, 'fateforge_slot_3_v2', null);
  }
  const meta = extra.meta || readJsonLocal(store, 'fateforge_meta_v2', {});
  const account = extra.account || null;
  const accountSnapshot = account ? {
    username: sanitizeUsername(account.username),
    avatar: String(account.avatar || 'vanguard').slice(0, 40),
    frameColor: Math.max(1, Math.min(6, Math.floor(Number(account.frameColor) || 1))),
    titleBadge: String(account.titleBadge || 'Forge Knight').slice(0, 32),
    bio: String(account.bio || 'Forge Challenger').replace(/[\u0000-\u001F\u007F]/g, '').slice(0, 80),
    level: Math.max(1, Math.floor(Number(account.level) || 1)),
    xp: Math.max(0, Math.floor(Number(account.xp) || 0)),
    embers: Math.max(0, Math.floor(Number(account.embers) || 0)),
    bankedGems: Math.max(0, Math.floor(Number(account.bankedGems) || 0)),
    bankedCoins: Math.max(0, Math.floor(Number(account.bankedCoins) || 0)),
    ownedItems: Array.isArray(account.ownedItems) ? account.ownedItems.filter((x) => typeof x === 'string') : [],
    equippedTheme: String(account.equippedTheme || 'theme_plum').slice(0, 40),
    equippedSword: String(account.equippedSword || 'sword_iron').slice(0, 40),
    activeCustomHeroId: account.activeCustomHeroId ? String(account.activeCustomHeroId).slice(0, 64) : null,
    starterHeroId: account.starterHeroId ? String(account.starterHeroId).slice(0, 64) : null,
    purchaseHistory: Array.isArray(account.purchaseHistory) ? account.purchaseHistory.slice(0, 100) : [],
    stats: account.stats || { runs: 0, wins: 0, bestWave: 0 },
    prefs: account.prefs || {},
  } : {};
  const customHeroes = Array.isArray(extra.customHeroes)
    ? extra.customHeroes
    : readJsonLocal(store, 'fateforge_custom_heroes_v1', []);
  const audioPrefs = extra.audioPrefs || readJsonLocal(store, 'fateforge_audio_prefs_v1', {});
  const bugReports = readJsonLocal(store, 'fateforge_bug_reports_v1', []);
  const battleReports = Array.isArray(extra.battleReports)
    ? extra.battleReports
    : readJsonLocal(store, 'fateforge_battle_reports_v1', []);

  return {
    schemaVersion: 2,
    clientUpdatedAt: new Date().toISOString(),
    meta: (meta && typeof meta === 'object' && !Array.isArray(meta)) ? meta : {},
    accountSnapshot,
    customHeroes: Array.isArray(customHeroes) ? customHeroes.slice(0, 12) : [],
    saveSlots,
    audioPrefs: (audioPrefs && typeof audioPrefs === 'object') ? audioPrefs : {},
    bugReports: Array.isArray(bugReports) ? bugReports.slice(0, 20) : [],
    battleReports: Array.isArray(battleReports) ? battleReports.slice(0, 60) : [],
  };
}

/** Build append-only `public.purchases` rows (supports IAP packs + Ember store buys). */
export function buildPurchaseRows(uid, purchaseHistory = [], fallbackIso = new Date().toISOString()) {
  if (!Array.isArray(purchaseHistory)) return [];
  const validCats = new Set(['currency_pack', 'character', 'sword', 'emote', 'theme', 'bundle', 'other']);
  const validModes = new Set(['simulated_iap', 'play_billing', 'app_store', 'ember_store', 'tebex_headless']);
  return purchaseHistory.slice(0, 100).filter((p) => String(p?.mode || '') !== 'tebex_headless').map((p, idx) => {
    const productId = String(p?.productId || p?.id || 'item').slice(0, 64);
    const receiptId = String(p?.receiptId || `${productId}_${String(p?.at || fallbackIso)}_${idx}`).replace(/[\s]/g, '_').slice(0, 96);
    const cat = String(p?.category || 'currency_pack');
    const mode = String(p?.mode || 'simulated_iap');
    return {
      id: receiptId,
      user_id: uid,
      product_id: productId,
      product_name: String(p?.name || productId).slice(0, 80),
      category: validCats.has(cat) ? cat : 'other',
      price_label: String(p?.price || '').slice(0, 32),
      embers_delta: Math.max(-1000000, Math.min(10000000, Math.floor(Number(p?.embers) || 0))),
      gems_delta: Math.max(0, Math.min(1000000, Math.floor(Number(p?.gems) || 0))),
      coins_delta: Math.max(0, Math.min(1000000, Math.floor(Number(p?.coins) || 0))),
      mode: validModes.has(mode) ? mode : 'simulated_iap',
      payload: p && typeof p === 'object' ? p : {},
      purchased_at: toSafeIso(p?.at, fallbackIso),
    };
  });
}

/** Build append-only `public.player_inventory` rows from ownedItems array. */
export function buildInventoryRows(uid, ownedItems = []) {
  if (!Array.isArray(ownedItems)) return [];
  const seen = new Set();
  const out = [];
  for (const rawId of ownedItems) {
    if (typeof rawId !== 'string' || !rawId.trim()) continue;
    const itemId = rawId.trim().slice(0, 64);
    if (seen.has(itemId)) continue;
    seen.add(itemId);
    const itemType = itemId.startsWith('hero_') ? 'character'
      : itemId.startsWith('sword_') ? 'sword'
      : itemId.startsWith('emote_') ? 'emote'
      : itemId.startsWith('theme_') ? 'theme'
      : 'other';
    out.push({ user_id: uid, item_id: itemId, item_type: itemType, acquired_via: 'store' });
  }
  return out;
}

/** Upload full snapshot + battle reports + purchases + inventory + heroes + bugs to Supabase. */
export async function pushFullSnapshot(snapshot, { silent = false } = {}) {
  if (!isSupabaseConfigured()) {
    _status = 'unconfigured';
    if (!silent) emitStatus();
    return { ok: false, error: formatConfigError() };
  }
  if (!isCloudSignedIn()) {
    setDirty(true);
    _status = 'signed_out';
    if (!silent) emitStatus();
    return { ok: false, error: 'Not signed in.' };
  }
  if (_inFlight) {
    _rerunRequested = true;
    setDirty(true, null, _session.user.id);
    return { ok: true, queued: true };
  }
  _inFlight = true;
  _rerunRequested = false;
  _status = 'syncing';
  _lastError = '';
  emitStatus();

  const uid = _session.user.id;
  const epoch = _sessionEpoch;
  if (!isValidUuid(uid)) return { ok: false, error: 'Invalid user ID.' };
  try {
    const acc = { ...(snapshot.accountSnapshot || {}) };
    const nowIso = new Date().toISOString();

    const profRes = await sbAuthFetch('/rest/v1/profiles?on_conflict=id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        id: uid,
        email: _session.user.email || null,
        username: sanitizeUsername(acc.username),
        avatar: String(acc.avatar || 'vanguard').slice(0, 40),
        frame_color: Math.max(1, Math.min(6, Math.floor(Number(acc.frameColor) || 1))),
        title_badge: String(acc.titleBadge || 'Forge Knight').slice(0, 32),
        bio: String(acc.bio || 'Forge Challenger').slice(0, 80),
        level: Math.max(1, Math.floor(Number(acc.level) || 1)),
        xp: Math.max(0, Math.floor(Number(acc.xp) || 0)),
        equipped_theme: String(acc.equippedTheme || 'theme_plum').slice(0, 40),
        equipped_sword: String(acc.equippedSword || 'sword_iron').slice(0, 40),
        active_custom_hero_id: acc.activeCustomHeroId ? String(acc.activeCustomHeroId).slice(0, 64) : null,
        starter_hero_id: acc.starterHeroId ? String(acc.starterHeroId).slice(0, 64) : null,
      },
    });
    if (!profRes.ok) throw new Error(profRes.error);

    // Merge local wallet changes as deltas against the last cloud baseline. The
    // database locks the profile row, so concurrent Tebex credits cannot be lost.
    const baseline = readWalletBaseline(uid);
    const walletRes = await sbAuthFetch('/rest/v1/rpc/merge_game_wallet_snapshot', {
      method: 'POST',
      body: {
        p_user_id: uid,
        p_local_embers: Math.max(0, Math.floor(Number(acc.embers ?? 120) || 0)),
        p_local_gems: Math.max(0, Math.floor(Number(acc.bankedGems) || 0)),
        p_local_coins: Math.max(0, Math.floor(Number(acc.bankedCoins) || 0)),
        p_base_embers: baseline?.embers ?? null,
        p_base_gems: baseline?.bankedGems ?? null,
        p_base_coins: baseline?.bankedCoins ?? null,
      },
    });
    if (!walletRes.ok) throw new Error(`Wallet sync failed: ${walletRes.error}`);
    const wallet = Array.isArray(walletRes.data) ? walletRes.data[0] : walletRes.data;
    if (!wallet || !Number.isFinite(Number(wallet.embers)) || !Number.isFinite(Number(wallet.banked_gems)) || !Number.isFinite(Number(wallet.banked_coins))) {
      throw new Error('Wallet sync returned an invalid balance response.');
    }
    acc.embers = Math.max(0, Math.floor(Number(wallet.embers)));
    acc.bankedGems = Math.max(0, Math.floor(Number(wallet.banked_gems)));
    acc.bankedCoins = Math.max(0, Math.floor(Number(wallet.banked_coins)));
    saveWalletBaseline(uid, { embers: acc.embers, bankedGems: acc.bankedGems, bankedCoins: acc.bankedCoins });

    const stateRes = await sbAuthFetch('/rest/v1/player_game_state?on_conflict=user_id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        user_id: uid,
        schema_version: snapshot.schemaVersion || 2,
        client_updated_at: toSafeIso(snapshot.clientUpdatedAt, nowIso),
        meta: snapshot.meta || {},
        account_snapshot: acc,
        custom_heroes: Array.isArray(snapshot.customHeroes) ? snapshot.customHeroes.slice(0, 12) : [],
        save_slots: snapshot.saveSlots || {},
        audio_prefs: snapshot.audioPrefs || {},
        bug_reports: Array.isArray(snapshot.bugReports) ? snapshot.bugReports.slice(0, 20) : [],
      },
    });
    if (!stateRes.ok) throw new Error(stateRes.error);

    const reports = Array.isArray(snapshot.battleReports) ? snapshot.battleReports.slice(0, 60) : [];
    if (reports.length) {
      const rows = reports.map((r) => {
        const rawOut = String(r.outcome || 'loss').toLowerCase();
        const safeOut = ['win', 'loss', 'lose', 'defeat'].includes(rawOut) ? rawOut : 'loss';
        return {
          id: String(r.id || `br_${Date.now()}_${Math.floor(Math.random() * 9999)}`).slice(0, 80),
          user_id: uid,
          wave: Math.max(1, Math.floor(Number(r.wave) || 1)),
          wave_name: String(r.waveName || '').slice(0, 80),
          arena_id: String(r.arenaId || r.biomeId || r.biome || '').slice(0, 48),
          mode: String(r.mode || 'campaign').slice(0, 32),
          commander_id: String(r.commanderId || '').slice(0, 48),
          outcome: safeOut,
          grade: String(r.grade || 'B').slice(0, 4),
          total_dmg: Math.max(0, Math.floor(Number(r.totalDmg) || 0)),
          total_heal: Math.max(0, Math.floor(Number(r.totalHeal) || 0)),
          squad_count: Math.max(0, Math.min(64, Math.floor(Number(r.squadCount) || 0))),
          mvp_name: String(r.mvpName || '').slice(0, 48),
          duration: Math.max(0, Math.min(86400, Number(r.duration) || 0)),
          payload: r,
          fought_at: toSafeIso(r.savedAt, nowIso),
        };
      });
      const repRes = await sbAuthFetch('/rest/v1/battle_reports?on_conflict=user_id,id', {
        method: 'POST',
        headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
        body: rows,
      });
      if (!repRes.ok) throw new Error(repRes.error);
    }

    // Sync dedicated append-only purchases ledger (gracefully skips HTTP 404 until schema v2 is run)
    const purchaseRows = buildPurchaseRows(uid, acc.purchaseHistory, nowIso);
    if (purchaseRows.length) {
      const purRes = await sbAuthFetch('/rest/v1/purchases?on_conflict=user_id,id', {
        method: 'POST',
        headers: { Prefer: 'resolution=ignore-duplicates,return=minimal' },
        body: purchaseRows,
      });
      if (!purRes.ok && purRes.status !== 404) throw new Error(`Purchases sync failed: ${purRes.error}`);
    }

    // Sync dedicated append-only permanent inventory (heroes, swords, emotes, themes)
    const invRows = buildInventoryRows(uid, acc.ownedItems);
    if (invRows.length) {
      const invRes = await sbAuthFetch('/rest/v1/player_inventory?on_conflict=user_id,item_id', {
        method: 'POST',
        headers: { Prefer: 'resolution=ignore-duplicates,return=minimal' },
        body: invRows,
      });
      if (!invRes.ok && invRes.status !== 404) throw new Error(`Inventory sync failed: ${invRes.error}`);
    }

    // Sync dedicated custom_heroes table
    const heroes = Array.isArray(snapshot.customHeroes) ? snapshot.customHeroes.slice(0, 12) : [];
    if (heroes.length) {
      const heroRows = heroes.filter((h) => h && h.id).map((h) => ({
        id: String(h.id).slice(0, 80),
        user_id: uid,
        name: sanitizeUsername(h.name, 'Hero'),
        base_id: String(h.baseId || 'vanguard').slice(0, 32),
        element: String(h.element || '').slice(0, 24),
        trait: String(h.trait || 'loyal').slice(0, 24),
        payload: h,
      }));
      if (heroRows.length) {
        const hRes = await sbAuthFetch('/rest/v1/custom_heroes?on_conflict=user_id,id', {
          method: 'POST',
          headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
          body: heroRows,
        });
        if (!hRes.ok && hRes.status !== 404) throw new Error(`Custom heroes sync failed: ${hRes.error}`);
      }
    }

    // Sync dedicated append-only bug_reports table
    const bugs = Array.isArray(snapshot.bugReports) ? snapshot.bugReports.slice(0, 20) : [];
    if (bugs.length) {
      const bugRows = bugs.map((b, i) => ({
        id: String(b?.id || `bug_${i}_${toSafeIso(b?.at, nowIso)}`).replace(/[\s]/g, '_').slice(0, 80),
        user_id: uid,
        category: String(b?.category || 'general').slice(0, 40),
        description: String(b?.description || b?.text || 'Bug report').slice(0, 1000),
        diagnostics: (b?.diagnostics && typeof b.diagnostics === 'object') ? b.diagnostics : {},
      }));
      const bRes = await sbAuthFetch('/rest/v1/bug_reports?on_conflict=user_id,id', {
        method: 'POST',
        headers: { Prefer: 'resolution=ignore-duplicates,return=minimal' },
        body: bugRows,
      });
      if (!bRes.ok && bRes.status !== 404) throw new Error(`Bug reports sync failed: ${bRes.error}`);
    }

    if (epoch !== _sessionEpoch) return { ok: false, error: 'Session changed.' };
    setDirty(false, null, uid);
    recordLastSync(nowIso, uid);
    _status = 'synced';
    _lastError = '';
    emitStatus();
    return { ok: true, syncedAt: nowIso };
  } catch (err) {
    if (epoch !== _sessionEpoch) return { ok: false, error: 'Session changed.' };
    setDirty(true, null, uid);
    _status = 'error';
    _lastError = String(err?.message || err || 'Sync failed.');
    emitStatus();
    return { ok: false, error: _lastError };
  } finally {
    _inFlight = false;
    if (_rerunRequested && isCloudSignedIn() && _snapshotProvider) {
      _rerunRequested = false;
      setTimeout(() => {
        try { pushFullSnapshot(_snapshotProvider(), { silent: true }).catch(() => {}); } catch { /* ignore */ }
      }, 250);
    }
  }
}

/** Pull full cloud snapshot + profile + battle reports from Supabase (checks ALL 3 endpoints!). */
export async function pullFullSnapshot() {
  if (!isSupabaseConfigured()) return { ok: false, error: formatConfigError() };
  if (!isCloudSignedIn()) return { ok: false, error: 'Not signed in.' };

  const uid = encodeURIComponent(_session.user.id);
  const [profRes, stateRes, repRes, purRes, invRes, heroRes] = await Promise.all([
    sbAuthFetch(`/rest/v1/profiles?id=eq.${uid}&select=*&limit=1`),
    sbAuthFetch(`/rest/v1/player_game_state?user_id=eq.${uid}&select=*&limit=1`),
    sbAuthFetch(`/rest/v1/battle_reports?user_id=eq.${uid}&select=*&order=fought_at.desc&limit=60`),
    sbAuthFetch(`/rest/v1/purchases?user_id=eq.${uid}&select=*&order=purchased_at.desc&limit=100`),
    sbAuthFetch(`/rest/v1/player_inventory?user_id=eq.${uid}&select=item_id&limit=500`),
    sbAuthFetch(`/rest/v1/custom_heroes?user_id=eq.${uid}&select=*&order=updated_at.desc&limit=12`),
  ]);
  if (!stateRes.ok) return { ok: false, error: stateRes.error };
  if (!profRes.ok) return { ok: false, error: `Profile fetch failed: ${profRes.error}` };
  if (!repRes.ok) return { ok: false, error: `Battle reports fetch failed: ${repRes.error}` };
  // Optional v2 tables gracefully tolerate HTTP 404 before schema v2 is executed
  if (!purRes.ok && purRes.status !== 404) return { ok: false, error: `Purchases fetch failed: ${purRes.error}` };
  if (!invRes.ok && invRes.status !== 404) return { ok: false, error: `Inventory fetch failed: ${invRes.error}` };
  if (!heroRes.ok && heroRes.status !== 404) return { ok: false, error: `Custom heroes fetch failed: ${heroRes.error}` };

  const profile = Array.isArray(profRes.data) ? profRes.data[0] || null : null;
  const row = Array.isArray(stateRes.data) ? stateRes.data[0] || null : null;
  const reportRows = Array.isArray(repRes.data) ? repRes.data : [];
  const purchaseRows = purRes.ok && Array.isArray(purRes.data) ? purRes.data : [];
  const inventoryRows = invRes.ok && Array.isArray(invRes.data) ? invRes.data : [];
  const heroRows = heroRes.ok && Array.isArray(heroRes.data) ? heroRes.data : [];

  const mergedAcc = { ...(row?.account_snapshot || {}) };
  // `profiles` owns the authoritative cloud wallet. Its values also become the
  // baseline used to merge future offline deltas without erasing Tebex credits.
  if (profile) {
    mergedAcc.embers = Math.max(0, Math.floor(Number(profile.embers) || 0));
    mergedAcc.bankedGems = Math.max(0, Math.floor(Number(profile.banked_gems) || 0));
    mergedAcc.bankedCoins = Math.max(0, Math.floor(Number(profile.banked_coins) || 0));
    saveWalletBaseline(_session.user.id, {
      embers: mergedAcc.embers,
      bankedGems: mergedAcc.bankedGems,
      bankedCoins: mergedAcc.bankedCoins,
    });
  }
  // Union-merge normalized inventory table so unlocked heroes/swords/emotes/themes are NEVER lost!
  const invIds = inventoryRows.map((x) => x.item_id).filter((x) => typeof x === 'string');
  if (invIds.length || Array.isArray(mergedAcc.ownedItems)) {
    mergedAcc.ownedItems = Array.from(new Set([...(Array.isArray(mergedAcc.ownedItems) ? mergedAcc.ownedItems : []), ...invIds]));
  }
  // Deduplicate purchase receipts by receiptId (table rows take priority over snapshot!)
  if (purchaseRows.length) {
    const byReceipt = new Map();
    for (const r of purchaseRows) {
      const rec = (r.payload && typeof r.payload === 'object' && r.payload.receiptId) ? r.payload : {
        receiptId: r.id, id: r.product_id, productId: r.product_id, name: r.product_name,
        category: r.category, price: r.price_label, embers: r.embers_delta,
        gems: r.gems_delta, coins: r.coins_delta, mode: r.mode, at: r.purchased_at,
      };
      byReceipt.set(rec.receiptId, rec);
    }
    for (const p of (Array.isArray(mergedAcc.purchaseHistory) ? mergedAcc.purchaseHistory : [])) {
      const k = p?.receiptId;
      if (k && !byReceipt.has(k)) byReceipt.set(k, p);
    }
    mergedAcc.purchaseHistory = Array.from(byReceipt.values()).slice(0, 100);
  }

  const mergedHeroes = heroRows.length
    ? heroRows.map((h) => (h.payload && typeof h.payload === 'object' && h.payload.id) ? h.payload : h)
    : (Array.isArray(row?.custom_heroes) ? row.custom_heroes : []);

  if (!row && !profile && !reportRows.length && !purchaseRows.length && !inventoryRows.length) {
    return { ok: true, exists: false, snapshot: null };
  }
  const hasState = Boolean(row && (
    (row.meta && Object.keys(row.meta).length) ||
    Object.keys(mergedAcc).length ||
    (row.save_slots && Object.keys(row.save_slots).length) ||
    mergedHeroes.length
  ));
  return {
    ok: true,
    exists: hasState || reportRows.length > 0 || purchaseRows.length > 0 || inventoryRows.length > 0,
    snapshot: {
      schemaVersion: row?.schema_version || 2,
      clientUpdatedAt: row?.client_updated_at || row?.updated_at || null,
      profile,
      meta: row?.meta || {},
      accountSnapshot: mergedAcc,
      customHeroes: mergedHeroes,
      saveSlots: row?.save_slots || {},
      audioPrefs: row?.audio_prefs || {},
      bugReports: Array.isArray(row?.bug_reports) ? row.bug_reports : [],
      battleReports: reportRows.map((r) => (r.payload && typeof r.payload === 'object' && r.payload.id) ? r.payload : {
        id: r.id, wave: r.wave, waveName: r.wave_name, arenaId: r.arena_id, mode: r.mode,
        commanderId: r.commander_id, outcome: r.outcome, grade: r.grade, totalDmg: r.total_dmg,
        totalHeal: r.total_heal, squadCount: r.squad_count, mvpName: r.mvp_name,
        duration: r.duration, savedAt: r.fought_at,
      }),
    },
  };
}

/** Restore a pulled snapshot into browser localStorage with deduped report merge & type guards. */
export function writeRestoredRawStorage(snapshot, customStorage = null) {
  const store = getStore(customStorage);
  if (!store || !snapshot) return;
  try {
    if (snapshot.meta && typeof snapshot.meta === 'object' && !Array.isArray(snapshot.meta) && Object.keys(snapshot.meta).length) {
      store.setItem('fateforge_meta_v2', JSON.stringify(snapshot.meta));
    }
    if (Array.isArray(snapshot.customHeroes)) {
      store.setItem('fateforge_custom_heroes_v1', JSON.stringify(snapshot.customHeroes.slice(0, 12)));
    }
    if (snapshot.audioPrefs && typeof snapshot.audioPrefs === 'object' && Object.keys(snapshot.audioPrefs).length) {
      store.setItem('fateforge_audio_prefs_v1', JSON.stringify(snapshot.audioPrefs));
    }
    if (Array.isArray(snapshot.bugReports)) {
      store.setItem('fateforge_bug_reports_v1', JSON.stringify(snapshot.bugReports.slice(0, 20)));
    }
    if (Array.isArray(snapshot.battleReports) && snapshot.battleReports.length) {
      const existing = readJsonLocal(store, 'fateforge_battle_reports_v1', []);
      const merged = mergeBattleReports(snapshot.battleReports, existing);
      store.setItem('fateforge_battle_reports_v1', JSON.stringify(merged));
    }
    const ss = snapshot.saveSlots || {};
    if (ss.active && typeof ss.active === 'object') store.setItem('fateforge_save_v2', JSON.stringify(ss.active));
    if (ss.slot1 && typeof ss.slot1 === 'object') store.setItem('fateforge_slot_1_v2', JSON.stringify(ss.slot1));
    if (ss.slot2 && typeof ss.slot2 === 'object') store.setItem('fateforge_slot_2_v2', JSON.stringify(ss.slot2));
    if (ss.slot3 && typeof ss.slot3 === 'object') store.setItem('fateforge_slot_3_v2', JSON.stringify(ss.slot3));
  } catch { /* ignore quota errors */ }
}

/** Debounced background auto-sync triggered after saves, purchases, unlocks & battles. */
export function scheduleCloudSync(getSnapshotFn = null) {
  if (!isSupabaseConfigured() || !isCloudSignedIn()) return;
  setDirty(true, null, _session.user.id);
  _status = 'pending';
  if (_syncTimer) clearTimeout(_syncTimer);
  _syncTimer = setTimeout(() => {
    _syncTimer = null;
    try {
      const provider = typeof getSnapshotFn === 'function' ? getSnapshotFn : _snapshotProvider;
      const snap = provider ? provider() : buildFullLocalSnapshot();
      pushFullSnapshot(snap, { silent: true }).catch(() => {});
    } catch { /* ignore */ }
  }, SUPABASE_CONFIG.syncDebounceMs);
}

/** Retry queued dirty sync automatically on reconnect or app startup. */
export function retryPendingSync() {
  if (!isSupabaseConfigured() || !isCloudSignedIn() || !isDirty()) return false;
  scheduleCloudSync(_snapshotProvider);
  return true;
}

loadPersisted();

if (typeof window !== 'undefined' && typeof window.addEventListener === 'function') {
  window.addEventListener('online', () => { retryPendingSync(); });
  if (typeof document !== 'undefined' && typeof document.addEventListener === 'function') {
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'hidden' && isCloudSignedIn() && isDirty() && _snapshotProvider) {
        try { pushFullSnapshot(_snapshotProvider(), { silent: true }).catch(() => {}); } catch { /* ignore */ }
      }
    });
  }
}
