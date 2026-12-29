/**
 * FATEFORGE — Offline-First Account, Profile, XP/Level & Cosmetic Store Service.
 * Zero external backend required (matches brief Section 12.2: offline-capable local saves).
 * Stores hashed passcodes per account — never plaintext passwords.
 */

import { EMOTES, FREE_EMOTE_IDS } from '../data/emotes.js';

const ACCOUNTS_KEY = 'fateforge_accounts_v1';
const ACTIVE_KEY = 'fateforge_active_account_v1';
const BATTLE_REPORTS_KEY = 'fateforge_battle_reports_v1';
const MAX_BATTLE_REPORTS = 60;

export const AVATAR_CHOICES = [
  { id: 'vanguard',   label: 'Knight',    img: 'assets/vanguard.jpg' },
  { id: 'ironclad',   label: 'Paladin',   img: 'assets/ironclad.jpg' },
  { id: 'skirmisher', label: 'Ranger',    img: 'assets/skirmisher.jpg' },
  { id: 'arcanist',   label: 'Sorceress', img: 'assets/arcanist.jpg' },
  { id: 'sunweaver',  label: 'Seraph',    img: 'assets/sunweaver.jpg' },
  { id: 'warg',       label: 'Warglord',  img: 'assets/warg.jpg' },
];

export const FRAME_COLORS = [
  { id: 1, name: 'Gold',    hex: '#e6b847' },
  { id: 2, name: 'Cyan',    hex: '#38ccfa' },
  { id: 3, name: 'Crimson', hex: '#f0525c' },
  { id: 4, name: 'Emerald', hex: '#4ddb80' },
  { id: 5, name: 'Violet',  hex: '#bd7afa' },
  { id: 6, name: 'Silver',  hex: '#d1dbe8' },
];

export const TITLE_BADGES = [
  'Forge Knight',
  'Slot Master',
  'Boss Slayer',
  'Arcane Ace',
  'Mythic Hunter',
  'Arena Legend',
];

export const DEFAULT_PREFS = {
  defaultSpeed: 1,
  screenShake: true,
  showPopups: true,
  autoSave: true,
};

let _memReports = [];

export const STORE_ITEMS = [
  // Collectible Purchasable Hero Characters (Earned Embers — Zero Real Money!)
  { id: 'hero_ironclad',    type: 'character', sprite: 'ironclad',        unitId: 'ironclad',   name: 'Lionheart Paladin', cost: 40, desc: 'Heavy steel & gold guardian with lion tower shield.' },
  { id: 'hero_warchief',    type: 'character', sprite: 'obsidian_guard',  unitId: 'ironclad',   name: 'Iron Warchief',     cost: 55, desc: 'Armored orc mercenary wielding a crimson shield & axe.' },
  { id: 'hero_valkyrie',    type: 'character', sprite: 'vanguard',        unitId: 'vanguard',   name: 'Dawn Valkyrie',     cost: 65, desc: 'Radiant frontline knight with holy ward aura.' },
  { id: 'hero_pyromancer',  type: 'character', sprite: 'arcanist',        unitId: 'arcanist',   name: 'Ember Sovereign',   cost: 70, desc: 'Crimson battle sorceress channeling arcane bursts.' },
  { id: 'hero_shadowblade', type: 'character', sprite: 'venom_stalker',   unitId: 'skirmisher', name: 'Night Stalker',     cost: 75, desc: 'Swift hooded ranger specializing in venom crits.' },
  { id: 'hero_berserker',   type: 'character', sprite: 'rift_berserker',  unitId: 'vanguard',   name: 'Rift Reaver',       cost: 80, desc: 'Ferocious crimson berserker built for critical chains.' },
  { id: 'hero_seraph',      type: 'character', sprite: 'sunweaver',       unitId: 'wisp',       name: 'Solar Seraph',      cost: 85, desc: 'Luminous spirit healer radiating protective wards.' },
  { id: 'hero_alpha',       type: 'character', sprite: 'alpha_dire',      unitId: 'warg',       name: 'Alpha Warglord',    cost: 90, desc: 'Relentless beast-rider with lifesteal strikes.' },
  // Collectible Purchasable Battle Emotes (Earned Embers)
  ...EMOTES.filter((e) => e.cost > 0).map((e) => ({
    id: e.id, type: 'emote', glyph: e.glyph, accent: e.accent, label: e.label, name: `${e.label} Emote`, cost: e.cost, desc: e.desc,
  })),
  // Smooth Dual-Combined Adaptive UI Frame Themes (Earned Embers)
  { id: 'theme_plum',     type: 'theme', name: 'Navy & Brass',         cost: 0,  desc: 'Classic slate-navy paired with warm aged brass.',      cssClass: '',               swatch: ['#1b2740', '#d4a64a'] },
  { id: 'theme_obsidian', type: 'theme', name: 'Obsidian & Gold',      cost: 40, desc: 'Velvet charcoal melted into molten amber-gold.',      cssClass: 'theme-obsidian', swatch: ['#161822', '#f0b429'] },
  { id: 'theme_frost',    type: 'theme', name: 'Glacier & Aurora',     cost: 55, desc: 'Cool glacier slate blended with aurora cyan.',        cssClass: 'theme-frost',    swatch: ['#173047', '#38d9f5'] },
  { id: 'theme_crimson',  type: 'theme', name: 'Crimson & Rose-Gold',  cost: 65, desc: 'Deep wine-iron softened with forged rose-gold.',      cssClass: 'theme-crimson',  swatch: ['#3b1824', '#f4a261'] },
  { id: 'theme_emerald',  type: 'theme', name: 'Emerald & Jade',       cost: 65, desc: 'Rich forest canopy blended with sunlit jade-gold.',   cssClass: 'theme-emerald',  swatch: ['#12332a', '#52e3a4'] },
  { id: 'theme_amethyst', type: 'theme', name: 'Amethyst & Astral',    cost: 75, desc: 'Midnight plum fused with shimmering violet-sky.',     cssClass: 'theme-amethyst', swatch: ['#2a1847', '#c084fc'] },
  { id: 'theme_sunset',   type: 'theme', name: 'Dusk & Amber Sky',     cost: 80, desc: 'Twilight indigo transitioning into warm coral-gold.', cssClass: 'theme-sunset',   swatch: ['#2b234d', '#fb923c'] },
  { id: 'theme_ivory',    type: 'theme', name: 'Alabaster & Sapphire', cost: 85, desc: 'Adaptive daylight ivory with royal sapphire trim.',   cssClass: 'theme-ivory',    swatch: ['#f0ead6', '#2563eb'] },
];

function getStore(custom) {
  if (custom) return custom;
  try {
    if (typeof localStorage !== 'undefined') return localStorage;
  } catch { /* ignore */ }
  return null;
}

/** Deterministic lightweight hash (FNV-1a double pass) for local offline passcode check. */
export function hashSecret(str) {
  const s = `FF_SALT_V1::${String(str || '')}`;
  let h1 = 0x811c9dc5;
  let h2 = 0x9e3779b9;
  for (let i = 0; i < s.length; i++) {
    const ch = s.charCodeAt(i);
    h1 = Math.imul(h1 ^ ch, 0x01000193) >>> 0;
    h2 = Math.imul(h2 ^ (ch + i), 0x85ebca6b) >>> 0;
  }
  return `${h1.toString(16).padStart(8, '0')}${h2.toString(16).padStart(8, '0')}`;
}

export function xpForNextLevel(level) {
  return 100 + Math.max(0, level - 1) * 60;
}

export function grantXp(account, amount) {
  if (!account || amount <= 0) return { leveledUp: false, levelsGained: 0, bonusEmbers: 0 };
  account.xp = (account.xp || 0) + Math.round(amount);
  account.level = account.level || 1;
  let gained = 0;
  let bonusEmbers = 0;
  while (account.xp >= xpForNextLevel(account.level)) {
    account.xp -= xpForNextLevel(account.level);
    account.level += 1;
    gained++;
    bonusEmbers += 15 + account.level * 2;
  }
  if (bonusEmbers > 0) account.embers = (account.embers || 0) + bonusEmbers;
  return { leveledUp: gained > 0, levelsGained: gained, bonusEmbers };
}

function defaultAccount(username, isGuest = false) {
  return {
    id: isGuest ? 'guest' : `acc_${username.toLowerCase().replace(/[^a-z0-9_]/g, '')}`,
    username: username.trim() || 'Guest',
    isGuest,
    passHash: '',
    createdAt: new Date().toISOString().slice(0, 10),
    avatar: 'vanguard',
    frameColor: 1,
    titleBadge: 'Forge Knight',
    bio: 'Forge Challenger',
    activeCustomHeroId: null,
    prefs: { ...DEFAULT_PREFS },
    level: 1,
    xp: 0,
    embers: 120, // Generous starter Embers so players can buy characters immediately!
    ownedItems: ['theme_plum', ...FREE_EMOTE_IDS],
    equippedTheme: 'theme_plum',
    stats: { runs: 0, wins: 0, bestWave: 0 },
  };
}

function hydrateAccount(acc) {
  if (!acc) return defaultAccount('Guest', true);
  return {
    ...defaultAccount(acc.username || 'Guest', Boolean(acc.isGuest)),
    ...acc,
    prefs: { ...DEFAULT_PREFS, ...(acc.prefs || {}) },
    stats: { runs: 0, wins: 0, bestWave: 0, ...(acc.stats || {}) },
  };
}

function readAll(store) {
  if (!store) return {};
  try {
    const raw = store.getItem(ACCOUNTS_KEY);
    return raw ? JSON.parse(raw) : {};
  } catch {
    return {};
  }
}

function writeAll(store, map) {
  if (!store) return;
  try {
    store.setItem(ACCOUNTS_KEY, JSON.stringify(map));
  } catch { /* ignore */ }
}

export function getActiveAccount(customStore = null) {
  const store = getStore(customStore);
  const all = readAll(store);
  let activeId = null;
  try { activeId = store?.getItem(ACTIVE_KEY); } catch { /* ignore */ }
  if (activeId && all[activeId]) return hydrateAccount(all[activeId]);
  return defaultAccount('Guest', true);
}

export function listAccounts(customStore = null) {
  const all = readAll(getStore(customStore));
  return Object.values(all).map((a) => hydrateAccount(a));
}

export function switchAccount(accountId, customStore = null) {
  const store = getStore(customStore);
  const all = readAll(store);
  if (accountId === 'guest') return signOutToGuest(customStore);
  if (!all[accountId]) return { ok: false, reason: 'Account not found.' };
  try { store?.setItem(ACTIVE_KEY, accountId); } catch { /* ignore */ }
  return { ok: true, account: hydrateAccount(all[accountId]) };
}

export function renameAccount(account, newName, customStore = null) {
  const clean = String(newName || '').trim();
  if (clean.length < 2 || clean.length > 18) {
    return { ok: false, reason: 'Username must be 2–18 characters.' };
  }
  const store = getStore(customStore);
  const all = readAll(store);
  const oldId = account.id;
  if (account.isGuest) {
    account.username = clean;
    saveAccount(account, customStore);
    return { ok: true, account };
  }
  const newId = `acc_${clean.toLowerCase().replace(/[^a-z0-9_]/g, '')}`;
  if (newId !== oldId && all[newId]) {
    return { ok: false, reason: 'That username is already taken on this device.' };
  }
  account.username = clean;
  account.id = newId;
  if (newId !== oldId) {
    delete all[oldId];
    // Migrate saved battle reports to new accountId
    const reports = loadBattleReports(null, customStore).map((r) => r.accountId === oldId ? { ...r, accountId: newId } : r);
    _writeReports(reports, store);
  }
  all[newId] = account;
  writeAll(store, all);
  try { store?.setItem(ACTIVE_KEY, newId); } catch { /* ignore */ }
  return { ok: true, account };
}

export function updateAccountProfile(account, patch = {}, customStore = null) {
  if (!account) return { ok: false, reason: 'No active account.' };
  if (typeof patch.avatar === 'string' && AVATAR_CHOICES.some((a) => a.id === patch.avatar)) {
    account.avatar = patch.avatar;
  }
  if (typeof patch.frameColor === 'number' && patch.frameColor >= 1 && patch.frameColor <= FRAME_COLORS.length) {
    account.frameColor = Math.round(patch.frameColor);
  }
  if (typeof patch.titleBadge === 'string' && TITLE_BADGES.includes(patch.titleBadge)) {
    account.titleBadge = patch.titleBadge;
  }
  if (typeof patch.bio === 'string') {
    account.bio = patch.bio.trim().slice(0, 48);
  }
  if ('activeCustomHeroId' in patch) {
    account.activeCustomHeroId = patch.activeCustomHeroId || null;
  }
  if (patch.prefs && typeof patch.prefs === 'object') {
    account.prefs = { ...DEFAULT_PREFS, ...(account.prefs || {}), ...patch.prefs };
  }
  saveAccount(account, customStore);
  return { ok: true, account };
}

export function changeAccountPassword(account, currentPw, newPw, customStore = null) {
  if (!account || account.isGuest) return { ok: false, reason: 'Sign in or create an account first.' };
  if (account.passHash !== hashSecret(currentPw)) return { ok: false, reason: 'Current password is incorrect.' };
  const next = String(newPw || '');
  if (next.length < 3) return { ok: false, reason: 'New password must be at least 3 characters.' };
  account.passHash = hashSecret(next);
  saveAccount(account, customStore);
  return { ok: true };
}

function _writeReports(list, store) {
  const clipped = list.slice(0, MAX_BATTLE_REPORTS);
  _memReports = clipped;
  if (!store) return;
  try {
    store.setItem(BATTLE_REPORTS_KEY, JSON.stringify(clipped));
  } catch { /* keep in-memory copy */ }
}

export function loadBattleReports(accountId = null, customStore = null) {
  const store = getStore(customStore);
  let list = _memReports;
  if (store) {
    try {
      const raw = store.getItem(BATTLE_REPORTS_KEY);
      if (raw) {
        const parsed = JSON.parse(raw);
        if (Array.isArray(parsed)) {
          list = parsed;
          if (!customStore) _memReports = parsed;
        }
      } else if (customStore) {
        list = [];
      }
    } catch { /* ignore */ }
  }
  if (!accountId) return [...list];
  return list.filter((r) => !r.accountId || r.accountId === accountId);
}

export function saveBattleReport(report, customStore = null) {
  const store = getStore(customStore);
  const existing = loadBattleReports(null, customStore);
  const entry = {
    id: `br_${Date.now()}_${Math.floor(Math.random() * 999)}`,
    at: new Date().toISOString(),
    accountId: report.accountId || 'guest',
    wave: report.wave || 1,
    mode: report.mode || 'campaign',
    biome: report.biome || 'ashen_sanctum',
    waveName: report.waveName || `Wave ${report.wave || 1}`,
    outcome: report.outcome === 'win' ? 'win' : 'lose',
    grade: report.grade || 'B',
    duration: Number((report.duration || 0).toFixed(1)),
    totalDmg: Math.round(report.totalDmg || 0),
    totalHeal: Math.round(report.totalHeal || 0),
    enemiesDefeated: report.enemiesDefeated || 0,
    squadCount: report.squadCount || (report.units?.length || 0),
    mvpName: report.mvpName || '',
    units: Array.isArray(report.units) ? report.units.slice(0, 12) : [],
  };
  const next = [entry, ...existing].slice(0, MAX_BATTLE_REPORTS);
  _writeReports(next, store);
  return entry;
}

export function clearBattleReports(accountId = null, customStore = null) {
  const store = getStore(customStore);
  if (!accountId) {
    _writeReports([], store);
    return [];
  }
  const kept = loadBattleReports(null, customStore).filter((r) => r.accountId !== accountId);
  _writeReports(kept, store);
  return kept;
}

export function saveAccount(account, customStore = null) {
  const store = getStore(customStore);
  if (!store || !account) return;
  const all = readAll(store);
  all[account.id] = account;
  writeAll(store, all);
  try { store.setItem(ACTIVE_KEY, account.id); } catch { /* ignore */ }
}

export function signUp(username, password, customStore = null) {
  const name = String(username || '').trim();
  const pw = String(password || '');
  if (name.length < 2 || name.length > 18) return { ok: false, reason: 'Username must be 2–18 characters.' };
  if (pw.length < 3) return { ok: false, reason: 'Password must be at least 3 characters.' };

  const store = getStore(customStore);
  const all = readAll(store);
  const id = `acc_${name.toLowerCase().replace(/[^a-z0-9_]/g, '')}`;
  if (all[id]) return { ok: false, reason: 'Username already exists. Sign in instead.' };

  const acc = defaultAccount(name, false);
  acc.passHash = hashSecret(pw);
  all[id] = acc;
  writeAll(store, all);
  try { store?.setItem(ACTIVE_KEY, id); } catch { /* ignore */ }
  return { ok: true, account: acc };
}

export function signIn(username, password, customStore = null) {
  const name = String(username || '').trim();
  const pw = String(password || '');
  const store = getStore(customStore);
  const all = readAll(store);
  const id = `acc_${name.toLowerCase().replace(/[^a-z0-9_]/g, '')}`;
  const acc = all[id];
  if (!acc) return { ok: false, reason: 'Account not found.' };
  if (acc.passHash !== hashSecret(pw)) return { ok: false, reason: 'Incorrect password.' };
  try { store?.setItem(ACTIVE_KEY, id); } catch { /* ignore */ }
  return { ok: true, account: acc };
}

export function signOutToGuest(customStore = null) {
  const store = getStore(customStore);
  try { store?.setItem(ACTIVE_KEY, 'guest'); } catch { /* ignore */ }
  return getActiveAccount(customStore);
}

export function buyStoreItem(account, itemId, customStore = null) {
  const item = STORE_ITEMS.find((x) => x.id === itemId);
  if (!item) return { ok: false, reason: 'Item not found.' };
  if (!account.ownedItems) account.ownedItems = ['theme_plum'];
  if (account.ownedItems.includes(itemId)) {
    if (item.type === 'theme') {
      account.equippedTheme = itemId;
      saveAccount(account, customStore);
    }
    return { ok: true, equipped: item.type === 'theme' };
  }
  if ((account.embers || 0) < item.cost) {
    return { ok: false, reason: `Need ${item.cost} Embers.` };
  }
  account.embers -= item.cost;
  account.ownedItems.push(itemId);
  if (item.type === 'theme') account.equippedTheme = itemId;
  saveAccount(account, customStore);
  return { ok: true, bought: true };
}
