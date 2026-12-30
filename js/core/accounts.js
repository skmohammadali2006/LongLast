/**
 * LongLast — Offline-First Account, Profile, XP/Level & Cosmetic Store Service.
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
const EXTRA_AVATARS = new Set(['obsidian_guard', 'venom_stalker', 'rift_berserker', 'alpha_dire']);
const isValidAvatar = (id) => AVATAR_CHOICES.some((a) => a.id === id) || EXTRA_AVATARS.has(id);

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
  // Purchasable Swords (Earned Embers — Zero Real Money! Real combat bonuses + slash glow!)
  { id: 'sword_iron',   type: 'sword', name: "Knight's Broadsword",   cost: 0,  atk: 5,  mag: 0,  spd: 0,    crit: 0,    burn: 0,    color: '#cbd5e1', glow: '#94a3b8', desc: '+5 ATK · Reliable starter steel blade.' },
  { id: 'sword_ember',  type: 'sword', name: 'Emberbrand Greatsword', cost: 45, atk: 12, mag: 4,  spd: 0,    crit: 0.04, burn: 0.12, color: '#fb923c', glow: '#f97316', desc: '+12 ATK · +12% Burn · Roaring furnace blade.' },
  { id: 'sword_frost',  type: 'sword', name: 'Frostbite Claymore',    cost: 55, atk: 10, mag: 6,  spd: 0,    crit: 0.10, burn: 0,    color: '#38bdf8', glow: '#0ea5e9', desc: '+10 ATK · +10% Crit · Glacial razor edge.' },
  { id: 'sword_venom',  type: 'sword', name: 'Viperfang Blade',       cost: 65, atk: 14, mag: 0,  spd: 0.08, crit: 0.06, burn: 0,    color: '#4ade80', glow: '#22c55e', desc: '+14 ATK · +8% SPD · Featherlight venom curve.' },
  { id: 'sword_storm',  type: 'sword', name: 'Stormcaller Katana',    cost: 80, atk: 16, mag: 6,  spd: 0.12, crit: 0.08, burn: 0,    color: '#fde047', glow: '#eab308', desc: '+16 ATK · +12% SPD · +8% Crit · Sky-forged steel.' },
  { id: 'sword_astral', type: 'sword', name: 'Starlight Greatsword',  cost: 95, atk: 22, mag: 12, spd: 0.06, crit: 0.15, burn: 0,    color: '#c084fc', glow: '#a855f7', desc: '+22 ATK · +12 MAG · +15% Crit · Cosmic blade.' },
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

const hasOwn = (obj, k) => Boolean(obj) && Object.prototype.hasOwnProperty.call(obj, k);

function randomHex(bytes = 8) {
  try {
    if (typeof crypto !== 'undefined' && crypto.getRandomValues) {
      const buf = new Uint8Array(bytes);
      crypto.getRandomValues(buf);
      return Array.from(buf, (b) => b.toString(16).padStart(2, '0')).join('');
    }
  } catch { /* fallback below */ }
  let out = '';
  for (let i = 0; i < bytes; i++) out += Math.floor(Math.random() * 256).toString(16).padStart(2, '0');
  return out;
}

/** Pure-JS SHA-256 (FIPS 180-4) — works synchronously in Node, Android WebView & file:// */
const SHA_K = [
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2,
];

function sha256Hex(msg) {
  const bytes = (typeof TextEncoder === 'function')
    ? new TextEncoder().encode(String(msg))
    : Array.from(unescape(encodeURIComponent(String(msg))), (c) => c.charCodeAt(0));
  const bitLen = bytes.length * 8;
  const padLen = ((56 - ((bytes.length + 1) % 64)) + 64) % 64;
  const total = bytes.length + 1 + padLen + 8;
  const buf = new Uint8Array(total);
  buf.set(bytes);
  buf[bytes.length] = 0x80;
  const dv = new DataView(buf.buffer);
  dv.setUint32(total - 8, Math.floor(bitLen / 0x100000000), false);
  dv.setUint32(total - 4, bitLen >>> 0, false);
  let h0=0x6a09e667,h1=0xbb67ae85,h2=0x3c6ef372,h3=0xa54ff53a,h4=0x510e527f,h5=0x9b05688c,h6=0x1f83d9ab,h7=0x5be0cd19;
  const w = new Uint32Array(64);
  const rotr = (n, x) => (x >>> n) | (x << (32 - n));
  for (let i = 0; i < total; i += 64) {
    for (let j = 0; j < 16; j++) w[j] = dv.getUint32(i + j * 4, false);
    for (let j = 16; j < 64; j++) {
      const s0 = rotr(7, w[j-15]) ^ rotr(18, w[j-15]) ^ (w[j-15] >>> 3);
      const s1 = rotr(17, w[j-2]) ^ rotr(19, w[j-2]) ^ (w[j-2] >>> 10);
      w[j] = (w[j-16] + s0 + w[j-7] + s1) >>> 0;
    }
    let a=h0,b=h1,c=h2,d=h3,e=h4,f=h5,g=h6,h=h7;
    for (let j = 0; j < 64; j++) {
      const S1 = rotr(6,e) ^ rotr(11,e) ^ rotr(25,e);
      const ch = (e & f) ^ ((~e) & g);
      const t1 = (h + S1 + ch + SHA_K[j] + w[j]) >>> 0;
      const S0 = rotr(2,a) ^ rotr(13,a) ^ rotr(22,a);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const t2 = (S0 + maj) >>> 0;
      h=g; g=f; f=e; e=(d + t1) >>> 0; d=c; c=b; b=a; a=(t1 + t2) >>> 0;
    }
    h0=(h0+a)>>>0; h1=(h1+b)>>>0; h2=(h2+c)>>>0; h3=(h3+d)>>>0;
    h4=(h4+e)>>>0; h5=(h5+f)>>>0; h6=(h6+g)>>>0; h7=(h7+h)>>>0;
  }
  return [h0,h1,h2,h3,h4,h5,h6,h7].map((x) => x.toString(16).padStart(8, '0')).join('');
}

function legacyHashSecret(str) {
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

function safeEqual(a, b) {
  const sa = String(a || ''), sb = String(b || '');
  if (sa.length !== sb.length) return false;
  let diff = 0;
  for (let i = 0; i < sa.length; i++) diff |= sa.charCodeAt(i) ^ sb.charCodeAt(i);
  return diff === 0;
}

/** Per-account salted iterated SHA-256 hash (`ff2$<salt>$<hex>`). */
export function hashSecret(str, salt = null) {
  const useSalt = salt || randomHex(8);
  let digest = sha256Hex(`FF_PW_V2::${useSalt}::${String(str || '')}`);
  for (let i = 0; i < 64; i++) digest = sha256Hex(`${digest}:${useSalt}:${i}`);
  return `ff2$${useSalt}$${digest}`;
}

function verifySecret(storedHash, password) {
  const h = String(storedHash || '');
  if (h.startsWith('ff2$')) {
    const parts = h.split('$');
    if (parts.length !== 3) return { ok: false, upgrade: false };
    return { ok: safeEqual(h, hashSecret(password, parts[1])), upgrade: false };
  }
  const ok = safeEqual(h, legacyHashSecret(password));
  return { ok, upgrade: ok };
}

function makeAccountId(username) {
  const slug = String(username || '').toLowerCase().replace(/[^a-z0-9_]/g, '');
  if (slug.length < 2) return null;
  if (slug === '__proto__' || slug === 'constructor' || slug === 'prototype' || slug === 'guest') return null;
  return `acc_${slug}`;
}

export function xpForNextLevel(level) {
  return 100 + Math.max(0, level - 1) * 60;
}

export function grantXp(account, amount) {
  const amt = Number(amount);
  if (!account || !Number.isFinite(amt) || amt <= 0) return { leveledUp: false, levelsGained: 0, bonusEmbers: 0 };
  account.xp = Math.max(0, Number(account.xp) || 0) + Math.round(amt);
  account.level = Math.max(1, Math.floor(Number(account.level) || 1));
  let gained = 0;
  let bonusEmbers = 0;
  while (account.xp >= xpForNextLevel(account.level) && gained < 100) {
    account.xp -= xpForNextLevel(account.level);
    account.level += 1;
    gained++;
    bonusEmbers += 15 + account.level * 2;
  }
  if (bonusEmbers > 0) account.embers = Math.max(0, Math.floor(Number(account.embers) || 0)) + bonusEmbers;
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
    starterHeroId: null,
    prefs: { ...DEFAULT_PREFS },
    level: 1,
    xp: 0,
    embers: 120, // Generous starter Embers so players can buy characters immediately!
    ownedItems: ['theme_plum', 'sword_iron', ...FREE_EMOTE_IDS],
    equippedTheme: 'theme_plum',
    equippedSword: 'sword_iron',
    bankedGems: 0,
    bankedCoins: 0,
    purchaseHistory: [],
    stats: { runs: 0, wins: 0, bestWave: 0 },
  };
}

function hydrateAccount(acc) {
  if (!acc || typeof acc !== 'object' || Array.isArray(acc)) return defaultAccount('Guest', true);
  const base = defaultAccount(String(acc.username || 'Guest').slice(0, 18), Boolean(acc.isGuest));
  const out = {
    ...base,
    ...acc,
    username: String(acc.username || 'Guest').trim().slice(0, 18) || 'Guest',
    bio: String(acc.bio || 'Forge Challenger').slice(0, 48),
    avatar: isValidAvatar(acc.avatar) ? acc.avatar : 'vanguard',
    frameColor: (Number.isInteger(acc.frameColor) && acc.frameColor >= 1 && acc.frameColor <= FRAME_COLORS.length) ? acc.frameColor : 1,
    titleBadge: TITLE_BADGES.includes(acc.titleBadge) ? acc.titleBadge : 'Forge Knight',
    level: Math.max(1, Math.floor(Number(acc.level) || 1)),
    xp: Math.max(0, Math.floor(Number(acc.xp) || 0)),
    embers: Math.max(0, Math.floor(Number.isFinite(Number(acc.embers)) ? Number(acc.embers) : base.embers)),
    ownedItems: Array.isArray(acc.ownedItems) ? Array.from(new Set(['sword_iron', 'theme_plum', ...acc.ownedItems.filter((x) => typeof x === 'string')])) : base.ownedItems,
    equippedSword: (typeof acc.equippedSword === 'string' && STORE_ITEMS.some((x) => x.id === acc.equippedSword && x.type === 'sword')) ? acc.equippedSword : 'sword_iron',
    bankedGems: Math.max(0, Math.floor(Number(acc.bankedGems) || 0)),
    bankedCoins: Math.max(0, Math.floor(Number(acc.bankedCoins) || 0)),
    purchaseHistory: Array.isArray(acc.purchaseHistory) ? acc.purchaseHistory.slice(0, 40) : [],
    prefs: { ...DEFAULT_PREFS, ...(acc.prefs && typeof acc.prefs === 'object' ? acc.prefs : {}) },
    stats: { runs: 0, wins: 0, bestWave: 0, ...(acc.stats && typeof acc.stats === 'object' ? acc.stats : {}) },
  };
  return out;
}

function readAll(store) {
  const map = Object.create(null);
  if (!store) return map;
  try {
    const raw = store.getItem(ACCOUNTS_KEY);
    if (!raw) return map;
    const parsed = JSON.parse(raw);
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) return map;
    for (const k of Object.keys(parsed)) {
      if (k === '__proto__' || k === 'constructor' || k === 'prototype') continue;
      map[k] = parsed[k];
    }
    return map;
  } catch {
    return map;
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
  if (activeId && hasOwn(all, activeId)) return hydrateAccount(all[activeId]);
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
  if (!hasOwn(all, accountId)) return { ok: false, reason: 'Account not found.' };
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
  const newId = makeAccountId(clean);
  if (!newId) {
    return { ok: false, reason: 'Use at least 2 letters or numbers (reserved names blocked).' };
  }
  if (newId !== oldId && hasOwn(all, newId)) {
    return { ok: false, reason: 'That username is already taken on this device.' };
  }
  account.username = clean;
  account.id = newId;
  if (newId !== oldId) {
    delete all[oldId];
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
  if (typeof patch.avatar === 'string' && isValidAvatar(patch.avatar)) {
    const owned = Array.isArray(account.ownedItems) ? account.ownedItems : [];
    const isBase = AVATAR_CHOICES.some((a) => a.id === patch.avatar);
    const ownsStoreAv = STORE_ITEMS.some((x) => x.type === 'character' && x.sprite === patch.avatar && owned.includes(x.id));
    if (isBase || ownsStoreAv) {
      account.avatar = patch.avatar;
    }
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
  if ('equippedSword' in patch) {
    const swId = patch.equippedSword || 'sword_iron';
    const owned = Array.isArray(account.ownedItems) ? account.ownedItems : [];
    if (STORE_ITEMS.some((x) => x.id === swId && x.type === 'sword') && (swId === 'sword_iron' || owned.includes(swId))) {
      account.equippedSword = swId;
    }
  }
  if ('starterHeroId' in patch) {
    const sid = patch.starterHeroId || null;
    const owned = Array.isArray(account.ownedItems) ? account.ownedItems : [];
    if (!sid || (STORE_ITEMS.some((x) => x.id === sid && x.type === 'character') && owned.includes(sid))) {
      account.starterHeroId = sid;
    }
  }
  if (patch.prefs && typeof patch.prefs === 'object') {
    account.prefs = { ...DEFAULT_PREFS, ...(account.prefs || {}), ...patch.prefs };
  }
  saveAccount(account, customStore);
  return { ok: true, account };
}

export function changeAccountPassword(account, currentPw, newPw, customStore = null) {
  if (!account || account.isGuest) return { ok: false, reason: 'Sign in or create an account first.' };
  const check = verifySecret(account.passHash, currentPw);
  if (!check.ok) return { ok: false, reason: 'Current password is incorrect.' };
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
  const id = makeAccountId(name);
  if (!id) return { ok: false, reason: 'Use at least 2 letters or numbers (reserved names blocked).' };
  if (hasOwn(all, id)) return { ok: false, reason: 'Username already exists. Sign in instead.' };

  const acc = defaultAccount(name, false);
  acc.id = id;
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
  const id = makeAccountId(name);
  if (!id || !hasOwn(all, id)) return { ok: false, reason: 'Account not found.' };
  const acc = hydrateAccount(all[id]);
  const check = verifySecret(acc.passHash, pw);
  if (!check.ok) return { ok: false, reason: 'Incorrect password.' };
  if (check.upgrade) {
    acc.passHash = hashSecret(pw);
    all[id] = acc;
    writeAll(store, all);
  }
  try { store?.setItem(ACTIVE_KEY, id); } catch { /* ignore */ }
  return { ok: true, account: acc };
}

export function signOutToGuest(customStore = null) {
  const store = getStore(customStore);
  try { store?.setItem(ACTIVE_KEY, 'guest'); } catch { /* ignore */ }
  return getActiveAccount(customStore);
}

export const CURRENCY_PACKS = [
  { id: 'pack_emb_s',  kind: 'embers', name: 'Spark Pouch',     price: '$0.99', embers: 150,  gems: 0,  coins: 0,  tag: 'STARTER',  accent: '#f59e0b', desc: '150 Embers for heroes, swords & perks.' },
  { id: 'pack_emb_m',  kind: 'embers', name: 'Blaze Chest',     price: '$2.99', embers: 550,  gems: 0,  coins: 0,  tag: 'POPULAR',  accent: '#fb923c', desc: '550 Embers (+100 bonus Embers).' },
  { id: 'pack_emb_l',  kind: 'embers', name: 'Inferno Vault',   price: '$9.99', embers: 2200, gems: 0,  coins: 0,  tag: 'BEST VALUE', accent: '#f97316', desc: '2,200 Embers (+700 bonus Embers).' },
  { id: 'pack_gem_s',  kind: 'gems',   name: 'Gem Satchel',     price: '$0.99', embers: 0,    gems: 8,  coins: 0,  tag: 'ASTRAL',   accent: '#38bdf8', desc: '8 Astral Gems for Evo Boost & Vault.' },
  { id: 'pack_gem_l',  kind: 'gems',   name: 'Starlight Coffer',price: '$4.99', embers: 0,    gems: 50, coins: 0,  tag: '+25%',     accent: '#0ea5e9', desc: '50 Astral Gems for rapid evolutions.' },
  { id: 'pack_coin_s', kind: 'coins',  name: 'Valor Purse',     price: '$0.99', embers: 0,    gems: 0,  coins: 12, tag: 'VALOR',    accent: '#fde047', desc: '12 Valor Coins for Heals & Tonics.' },
  { id: 'pack_coin_l', kind: 'coins',  name: 'Warlord Treasury',price: '$4.99', embers: 0,    gems: 0,  coins: 75, tag: '+25%',     accent: '#eab308', desc: '75 Valor Coins for Army Cap & buffs.' },
  { id: 'pack_royal',  kind: 'bundle', name: 'Royal Forge Box', price: '$6.99', embers: 900,  gems: 25, coins: 35, tag: 'MEGA BOX', accent: '#c084fc', desc: '900 Embers + 25 Gems + 35 Valor Coins!' },
];

/**
 * Billing adapter entrypoint (simulated locally in offline/GitHub preview builds;
 * swap implementation for Google Play Billing / App Store IAP receipt verification in prod).
 */
export function purchaseCurrencyPack(account, packId, activeRunEconomy = null, customStore = null) {
  const pack = CURRENCY_PACKS.find((p) => p.id === packId);
  if (!pack || !account) return { ok: false, reason: 'Pack not found.' };
  const emb = Math.max(0, Math.floor(Number(pack.embers) || 0));
  const gems = Math.max(0, Math.floor(Number(pack.gems) || 0));
  const coins = Math.max(0, Math.floor(Number(pack.coins) || 0));
  account.embers = Math.max(0, Math.floor(Number(account.embers) || 0)) + emb;
  if (activeRunEconomy) {
    if (gems) activeRunEconomy.gems = Math.max(0, Math.floor(Number(activeRunEconomy.gems) || 0)) + gems;
    if (coins) activeRunEconomy.coins = Math.max(0, Math.floor(Number(activeRunEconomy.coins) || 0)) + coins;
  } else {
    account.bankedGems = Math.max(0, Math.floor(Number(account.bankedGems) || 0)) + gems;
    account.bankedCoins = Math.max(0, Math.floor(Number(account.bankedCoins) || 0)) + coins;
  }
  if (!Array.isArray(account.purchaseHistory)) account.purchaseHistory = [];
  const receiptId = `pur_${Date.now().toString(36)}_${randomHex(4)}`;
  account.purchaseHistory.unshift({
    receiptId,
    id: pack.id,
    productId: pack.id,
    name: pack.name,
    category: pack.kind === 'bundle' ? 'bundle' : 'currency_pack',
    price: pack.price,
    at: new Date().toISOString(),
    embers: emb,
    gems,
    coins,
    mode: 'simulated_iap',
  });
  if (account.purchaseHistory.length > 100) account.purchaseHistory.length = 100;
  saveAccount(account, customStore);
  return { ok: true, pack, receiptId, deliveredToRun: Boolean(activeRunEconomy && (gems || coins)) };
}

export function buyStoreItem(account, itemId, customStore = null) {
  const item = STORE_ITEMS.find((x) => x.id === itemId);
  if (!item) return { ok: false, reason: 'Item not found.' };
  if (!account.ownedItems) account.ownedItems = ['theme_plum'];
  if (account.ownedItems.includes(itemId)) {
    if (item.type === 'theme') {
      account.equippedTheme = itemId;
      saveAccount(account, customStore);
    } else if (item.type === 'sword') {
      account.equippedSword = itemId;
      saveAccount(account, customStore);
    }
    return { ok: true, equipped: item.type === 'theme' || item.type === 'sword' };
  }
  if (!Number.isFinite(item.cost) || item.cost < 0) return { ok: false, reason: 'Invalid price.' };
  const bal = Math.max(0, Math.floor(Number(account.embers) || 0));
  if (bal < item.cost) {
    return { ok: false, reason: `Need ${item.cost} Embers.` };
  }
  account.embers = bal - item.cost;
  account.ownedItems.push(itemId);
  if (item.type === 'theme') account.equippedTheme = itemId;
  if (item.type === 'sword') account.equippedSword = itemId;
  if (!Array.isArray(account.purchaseHistory)) account.purchaseHistory = [];
  account.purchaseHistory.unshift({
    receiptId: `pur_${Date.now().toString(36)}_${randomHex(4)}`,
    id: item.id,
    productId: item.id,
    name: item.name,
    category: ['character', 'sword', 'emote', 'theme'].includes(item.type) ? item.type : 'other',
    price: `${item.cost} Emb`,
    at: new Date().toISOString(),
    embers: -item.cost,
    gems: 0,
    coins: 0,
    mode: 'ember_store',
  });
  if (account.purchaseHistory.length > 100) account.purchaseHistory.length = 100;
  saveAccount(account, customStore);
  return { ok: true, bought: true };
}
