/**
 * LongLast — Zero-Dependency Supabase Auth & Full Cloud State Sync Engine.
 * Works offline-first: queues dirty changes locally and restores EVERY saved
 * localStorage record when signing in on a new device!
 */
import { SUPABASE_CONFIG, isSupabaseConfigured, normalizeBaseUrl } from './supabase_config.js';

const SESSION_KEY = 'longlast_supabase_session_v1';
const GATE_KEY = 'longlast_auth_gate_done_v1';
const DIRTY_KEY = 'longlast_sync_dirty_v1';
const LAST_SYNC_KEY = 'longlast_last_sync_at_v1';

let _session = null;
let _status = isSupabaseConfigured() ? 'idle' : 'unconfigured';
let _lastError = '';
let _lastSyncAt = null;
let _syncTimer = null;
let _inFlight = false;
let _listeners = new Set();

function getStore(custom) {
  if (custom) return custom;
  try {
    if (typeof localStorage !== 'undefined') return localStorage;
  } catch { /* ignore */ }
  return null;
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

function loadPersisted() {
  const store = getStore();
  if (!store) return;
  try {
    const raw = store.getItem(SESSION_KEY);
    if (raw) {
      const parsed = JSON.parse(raw);
      if (parsed && parsed.access_token && parsed.user?.id) _session = parsed;
    }
  } catch { _session = null; }
  try {
    const ts = store.getItem(LAST_SYNC_KEY);
    if (ts) _lastSyncAt = ts;
  } catch { /* ignore */ }
  if (!isSupabaseConfigured()) _status = 'unconfigured';
  else if (_session) _status = isDirty() ? 'pending' : 'synced';
  else _status = 'signed_out';
}

function saveSession(session) {
  _session = session || null;
  const store = getStore();
  if (!store) return;
  try {
    if (_session) store.setItem(SESSION_KEY, JSON.stringify(_session));
    else store.removeItem(SESSION_KEY);
  } catch { /* ignore */ }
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
  try { store.setItem(GATE_KEY, '1'); store.setItem(`${GATE_KEY}_mode`, String(mode)); } catch { /* ignore */ }
}

export function isDirty(customStorage = null) {
  const store = getStore(customStorage);
  if (!store) return false;
  try { return store.getItem(DIRTY_KEY) === '1'; } catch { return false; }
}

export function setDirty(flag, customStorage = null) {
  const store = getStore(customStorage);
  if (!store) return;
  try {
    if (flag) store.setItem(DIRTY_KEY, '1');
    else store.removeItem(DIRTY_KEY);
  } catch { /* ignore */ }
}

function recordLastSync(iso) {
  _lastSyncAt = iso;
  const store = getStore();
  if (!store) return;
  try { store.setItem(LAST_SYNC_KEY, iso); } catch { /* ignore */ }
}

export function getCloudSession() {
  return _session;
}

export function getCloudUser() {
  return _session?.user || null;
}

export function isCloudSignedIn() {
  return Boolean(_session?.access_token && _session?.user?.id);
}

export function getSyncStatus() {
  return {
    configured: isSupabaseConfigured(),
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
    return { ok: false, offline: false, status: 0, error: 'Supabase not configured yet. Add your URL & anon key in js/core/supabase_config.js.' };
  }
  if (typeof fetch !== 'function') {
    return { ok: false, offline: true, status: 0, error: 'Network unavailable.' };
  }
  const url = `${normalizeBaseUrl()}${path}`;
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

function isTokenExpiringSoon() {
  if (!_session?.expires_at) return false;
  return (Date.now() / 1000) >= (_session.expires_at - 90);
}

export async function refreshCloudSession() {
  if (!_session?.refresh_token) return { ok: false, error: 'No refresh token.' };
  const res = await sbFetch('/auth/v1/token?grant_type=refresh_token', {
    method: 'POST',
    useAuth: false,
    body: { refresh_token: _session.refresh_token },
  });
  if (!res.ok || !res.data?.access_token) {
    if (res.status === 400 || res.status === 401) {
      saveSession(null);
      _status = 'signed_out';
      emitStatus();
    }
    return { ok: false, error: res.error || 'Session expired.' };
  }
  const expiresAt = res.data.expires_at || Math.floor(Date.now() / 1000) + (res.data.expires_in || 3600);
  saveSession({ ...res.data, expires_at: expiresAt });
  return { ok: true, session: _session };
}

async function ensureValidToken() {
  if (!_session?.access_token) return false;
  if (isTokenExpiringSoon()) {
    const r = await refreshCloudSession();
    return r.ok;
  }
  return true;
}

export async function cloudSignUp(email, password, username = '') {
  const cleanEmail = String(email || '').trim().toLowerCase();
  const cleanPw = String(password || '');
  const cleanName = String(username || '').trim().slice(0, 18) || cleanEmail.split('@')[0] || 'Forgemaster';
  if (!cleanEmail.includes('@') || cleanEmail.length < 5) return { ok: false, error: 'Enter a valid email address.' };
  if (cleanPw.length < 6) return { ok: false, error: 'Password must be at least 6 characters.' };
  if (!isSupabaseConfigured()) return { ok: false, error: 'Supabase is not configured yet. Add your URL & anon key in supabase_config.js, or tap Play Offline / Guest.' };

  const res = await sbFetch('/auth/v1/signup', {
    method: 'POST',
    useAuth: false,
    body: { email: cleanEmail, password: cleanPw, data: { username: cleanName } },
  });
  if (!res.ok) return { ok: false, error: res.error };
  if (res.data?.access_token) {
    const expiresAt = res.data.expires_at || Math.floor(Date.now() / 1000) + (res.data.expires_in || 3600);
    saveSession({ ...res.data, expires_at: expiresAt });
    markAuthGateDone('signed_in');
    _status = 'synced';
    _lastError = '';
    emitStatus();
    return { ok: true, session: _session, user: res.data.user, needsConfirmation: false };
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
  if (!cleanEmail.includes('@')) return { ok: false, error: 'Enter a valid email address.' };
  if (!cleanPw) return { ok: false, error: 'Enter your password.' };
  if (!isSupabaseConfigured()) return { ok: false, error: 'Supabase is not configured yet. Add your URL & anon key in supabase_config.js, or tap Play Offline / Guest.' };

  const res = await sbFetch('/auth/v1/token?grant_type=password', {
    method: 'POST',
    useAuth: false,
    body: { email: cleanEmail, password: cleanPw },
  });
  if (!res.ok || !res.data?.access_token) return { ok: false, error: res.error || 'Invalid email or password.' };
  const expiresAt = res.data.expires_at || Math.floor(Date.now() / 1000) + (res.data.expires_in || 3600);
  saveSession({ ...res.data, expires_at: expiresAt });
  markAuthGateDone('signed_in');
  _status = 'synced';
  _lastError = '';
  emitStatus();
  return { ok: true, session: _session, user: res.data.user };
}

export async function cloudSignOut() {
  if (_syncTimer) { clearTimeout(_syncTimer); _syncTimer = null; }
  if (_session?.access_token && isSupabaseConfigured()) {
    await sbFetch('/auth/v1/logout', { method: 'POST' }).catch(() => {});
  }
  saveSession(null);
  setDirty(false);
  _status = isSupabaseConfigured() ? 'signed_out' : 'unconfigured';
  _lastError = '';
  emitStatus();
  return { ok: true };
}

export async function cloudResetPassword(email) {
  const cleanEmail = String(email || '').trim().toLowerCase();
  if (!cleanEmail.includes('@')) return { ok: false, error: 'Enter your account email first.' };
  const res = await sbFetch('/auth/v1/recover', {
    method: 'POST',
    useAuth: false,
    body: { email: cleanEmail },
  });
  return res.ok ? { ok: true } : { ok: false, error: res.error };
}

function readJsonLocal(store, key, fallback) {
  try {
    const raw = store?.getItem(key);
    return raw ? JSON.parse(raw) : fallback;
  } catch { return fallback; }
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
    username: account.username,
    avatar: account.avatar,
    frameColor: account.frameColor,
    titleBadge: account.titleBadge,
    bio: account.bio,
    level: account.level,
    xp: account.xp,
    embers: account.embers,
    bankedGems: account.bankedGems || 0,
    bankedCoins: account.bankedCoins || 0,
    ownedItems: Array.isArray(account.ownedItems) ? account.ownedItems : [],
    equippedTheme: account.equippedTheme || 'theme_plum',
    equippedSword: account.equippedSword || 'sword_iron',
    activeCustomHeroId: account.activeCustomHeroId || null,
    starterHeroId: account.starterHeroId || null,
    purchaseHistory: Array.isArray(account.purchaseHistory) ? account.purchaseHistory : [],
    stats: account.stats || { runs: 0, wins: 0, bestWave: 0 },
    prefs: account.prefs || {},
  } : {};
  const customHeroes = extra.customHeroes || readJsonLocal(store, 'fateforge_custom_heroes_v1', []);
  const audioPrefs = extra.audioPrefs || readJsonLocal(store, 'fateforge_audio_prefs_v1', {});
  const bugReports = readJsonLocal(store, 'fateforge_bug_reports_v1', []);
  const battleReports = Array.isArray(extra.battleReports)
    ? extra.battleReports
    : readJsonLocal(store, 'fateforge_battle_reports_v1', []);

  return {
    schemaVersion: 2,
    clientUpdatedAt: new Date().toISOString(),
    meta,
    accountSnapshot,
    customHeroes,
    saveSlots,
    audioPrefs,
    bugReports,
    battleReports,
  };
}

/** Upload full snapshot + battle report rows to Supabase under auth.uid(). */
export async function pushFullSnapshot(snapshot, { silent = false } = {}) {
  if (!isSupabaseConfigured()) {
    _status = 'unconfigured';
    if (!silent) emitStatus();
    return { ok: false, error: 'Supabase not configured.' };
  }
  if (!isCloudSignedIn()) {
    setDirty(true);
    _status = 'signed_out';
    if (!silent) emitStatus();
    return { ok: false, error: 'Not signed in.' };
  }
  if (_inFlight) {
    setDirty(true);
    return { ok: false, error: 'Sync already in progress.' };
  }
  _inFlight = true;
  _status = 'syncing';
  _lastError = '';
  emitStatus();

  try {
    const valid = await ensureValidToken();
    if (!valid) {
      setDirty(true);
      _status = 'error';
      _lastError = 'Session expired. Please sign in again.';
      emitStatus();
      return { ok: false, error: _lastError };
    }
    const uid = _session.user.id;
    const acc = snapshot.accountSnapshot || {};
    const nowIso = new Date().toISOString();

    const profRes = await sbFetch('/rest/v1/profiles?on_conflict=id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        id: uid,
        email: _session.user.email || null,
        username: acc.username || 'Forgemaster',
        avatar: acc.avatar || 'vanguard',
        frame_color: acc.frameColor || 1,
        title_badge: acc.titleBadge || 'Forge Knight',
        bio: acc.bio || 'Forge Challenger',
        level: acc.level || 1,
        xp: acc.xp || 0,
        embers: acc.embers ?? 120,
        banked_gems: acc.bankedGems || 0,
        banked_coins: acc.bankedCoins || 0,
        equipped_theme: acc.equippedTheme || 'theme_plum',
        equipped_sword: acc.equippedSword || 'sword_iron',
        active_custom_hero_id: acc.activeCustomHeroId || null,
        starter_hero_id: acc.starterHeroId || null,
      },
    });
    if (!profRes.ok) throw new Error(profRes.error);

    const stateRes = await sbFetch('/rest/v1/player_game_state?on_conflict=user_id', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
      body: {
        user_id: uid,
        schema_version: snapshot.schemaVersion || 2,
        client_updated_at: snapshot.clientUpdatedAt || nowIso,
        meta: snapshot.meta || {},
        account_snapshot: acc,
        custom_heroes: Array.isArray(snapshot.customHeroes) ? snapshot.customHeroes : [],
        save_slots: snapshot.saveSlots || {},
        audio_prefs: snapshot.audioPrefs || {},
        bug_reports: Array.isArray(snapshot.bugReports) ? snapshot.bugReports : [],
      },
    });
    if (!stateRes.ok) throw new Error(stateRes.error);

    const reports = Array.isArray(snapshot.battleReports) ? snapshot.battleReports.slice(0, 60) : [];
    if (reports.length) {
      const rows = reports.map((r) => ({
        id: String(r.id || `br_${Date.now()}_${Math.floor(Math.random() * 9999)}`),
        user_id: uid,
        wave: Number(r.wave) || 1,
        wave_name: r.waveName || '',
        arena_id: r.arenaId || r.biomeId || r.biome || '',
        mode: r.mode || 'campaign',
        commander_id: r.commanderId || '',
        outcome: r.outcome || 'loss',
        grade: r.grade || 'B',
        total_dmg: Number(r.totalDmg) || 0,
        total_heal: Number(r.totalHeal) || 0,
        squad_count: Number(r.squadCount) || 0,
        mvp_name: r.mvpName || '',
        duration: Number(r.duration) || 0,
        payload: r,
        fought_at: r.savedAt ? new Date(r.savedAt).toISOString() : nowIso,
      }));
      const repRes = await sbFetch('/rest/v1/battle_reports?on_conflict=user_id,id', {
        method: 'POST',
        headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
        body: rows,
      });
      if (!repRes.ok) throw new Error(repRes.error);
    }

    setDirty(false);
    recordLastSync(nowIso);
    _status = 'synced';
    _lastError = '';
    emitStatus();
    return { ok: true, syncedAt: nowIso };
  } catch (err) {
    setDirty(true);
    _status = 'error';
    _lastError = String(err?.message || err || 'Sync failed.');
    emitStatus();
    return { ok: false, error: _lastError };
  } finally {
    _inFlight = false;
  }
}

/** Pull full cloud snapshot + profile + battle reports from Supabase. */
export async function pullFullSnapshot() {
  if (!isSupabaseConfigured()) return { ok: false, error: 'Supabase not configured.' };
  if (!isCloudSignedIn()) return { ok: false, error: 'Not signed in.' };
  const valid = await ensureValidToken();
  if (!valid) return { ok: false, error: 'Session expired. Please sign in again.' };

  const uid = encodeURIComponent(_session.user.id);
  const [profRes, stateRes, repRes] = await Promise.all([
    sbFetch(`/rest/v1/profiles?id=eq.${uid}&select=*&limit=1`),
    sbFetch(`/rest/v1/player_game_state?user_id=eq.${uid}&select=*&limit=1`),
    sbFetch(`/rest/v1/battle_reports?user_id=eq.${uid}&select=*&order=fought_at.desc&limit=60`),
  ]);
  if (!stateRes.ok) return { ok: false, error: stateRes.error };
  const profile = Array.isArray(profRes.data) ? profRes.data[0] || null : null;
  const row = Array.isArray(stateRes.data) ? stateRes.data[0] || null : null;
  const reportRows = Array.isArray(repRes.data) ? repRes.data : [];
  if (!row && !profile && !reportRows.length) {
    return { ok: true, exists: false, snapshot: null };
  }
  const hasState = Boolean(row && (
    (row.meta && Object.keys(row.meta).length) ||
    (row.account_snapshot && Object.keys(row.account_snapshot).length) ||
    (row.save_slots && Object.keys(row.save_slots).length) ||
    (Array.isArray(row.custom_heroes) && row.custom_heroes.length)
  ));
  return {
    ok: true,
    exists: hasState || reportRows.length > 0,
    snapshot: {
      schemaVersion: row?.schema_version || 2,
      clientUpdatedAt: row?.client_updated_at || row?.updated_at || null,
      profile,
      meta: row?.meta || {},
      accountSnapshot: row?.account_snapshot || {},
      customHeroes: Array.isArray(row?.custom_heroes) ? row.custom_heroes : [],
      saveSlots: row?.save_slots || {},
      audioPrefs: row?.audio_prefs || {},
      bugReports: Array.isArray(row?.bug_reports) ? row.bug_reports : [],
      battleReports: reportRows.map((r) => r.payload && typeof r.payload === 'object' ? r.payload : {
        id: r.id, wave: r.wave, waveName: r.wave_name, arenaId: r.arena_id, mode: r.mode,
        commanderId: r.commander_id, outcome: r.outcome, grade: r.grade, totalDmg: r.total_dmg,
        totalHeal: r.total_heal, squadCount: r.squad_count, mvpName: r.mvp_name,
        duration: r.duration, savedAt: r.fought_at,
      }),
    },
  };
}

/** Restore a pulled snapshot into browser localStorage (slots, heroes, audio, bug reports, battle reports). */
export function writeRestoredRawStorage(snapshot, customStorage = null) {
  const store = getStore(customStorage);
  if (!store || !snapshot) return;
  try {
    if (snapshot.meta && Object.keys(snapshot.meta).length) {
      store.setItem('fateforge_meta_v2', JSON.stringify(snapshot.meta));
    }
    if (Array.isArray(snapshot.customHeroes)) {
      store.setItem('fateforge_custom_heroes_v1', JSON.stringify(snapshot.customHeroes));
    }
    if (snapshot.audioPrefs && Object.keys(snapshot.audioPrefs).length) {
      store.setItem('fateforge_audio_prefs_v1', JSON.stringify(snapshot.audioPrefs));
    }
    if (Array.isArray(snapshot.bugReports)) {
      store.setItem('fateforge_bug_reports_v1', JSON.stringify(snapshot.bugReports));
    }
    if (Array.isArray(snapshot.battleReports)) {
      store.setItem('fateforge_battle_reports_v1', JSON.stringify(snapshot.battleReports.slice(0, 60)));
    }
    const ss = snapshot.saveSlots || {};
    if (ss.active) store.setItem('fateforge_save_v2', JSON.stringify(ss.active));
    if (ss.slot1) store.setItem('fateforge_slot_1_v2', JSON.stringify(ss.slot1));
    if (ss.slot2) store.setItem('fateforge_slot_2_v2', JSON.stringify(ss.slot2));
    if (ss.slot3) store.setItem('fateforge_slot_3_v2', JSON.stringify(ss.slot3));
  } catch { /* ignore quota errors */ }
}

/** Debounced background auto-sync triggered after saves, purchases, unlocks & battles. */
export function scheduleCloudSync(getSnapshotFn) {
  if (!isSupabaseConfigured() || !isCloudSignedIn()) return;
  setDirty(true);
  _status = 'pending';
  if (_syncTimer) clearTimeout(_syncTimer);
  _syncTimer = setTimeout(() => {
    _syncTimer = null;
    try {
      const snap = typeof getSnapshotFn === 'function' ? getSnapshotFn() : buildFullLocalSnapshot();
      pushFullSnapshot(snap, { silent: true }).catch(() => {});
    } catch { /* ignore */ }
  }, SUPABASE_CONFIG.syncDebounceMs);
}

loadPersisted();
