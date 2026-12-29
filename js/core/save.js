/**
 * LongLast — Versioned Save Manager with safe backup & validation.
 * Works in browser localStorage and falls back gracefully in Node.js tests.
 */
import { SCHEMA_VERSION } from '../data/content.js';

const SAVE_KEY = 'fateforge_save_v2';
const BACKUP_KEY = 'fateforge_save_v2_backup';
const META_KEY = 'fateforge_meta_v2';

function getStorage(customStorage) {
  if (customStorage) return customStorage;
  try {
    if (typeof localStorage !== 'undefined') return localStorage;
  } catch {
    // Ignore storage errors in sandboxed iframes
  }
  return null;
}

export function saveRun(runSnapshot, customStorage = null) {
  const store = getStorage(customStorage);
  if (!store) return { ok: false, reason: 'Storage unavailable' };
  try {
    const payload = JSON.stringify({
      schemaVersion: SCHEMA_VERSION,
      savedAt: new Date().toISOString(),
      run: runSnapshot,
    });
    const prev = store.getItem(SAVE_KEY);
    if (prev) store.setItem(BACKUP_KEY, prev);
    store.setItem(SAVE_KEY, payload);
    return { ok: true };
  } catch (err) {
    return { ok: false, reason: String(err) };
  }
}

export function loadRun(customStorage = null) {
  const store = getStorage(customStorage);
  if (!store) return null;

  for (const key of [SAVE_KEY, BACKUP_KEY]) {
    try {
      const raw = store.getItem(key);
      if (!raw) continue;
      const parsed = JSON.parse(raw);
      if (parsed && parsed.schemaVersion === SCHEMA_VERSION && parsed.run && Array.isArray(parsed.run.units)) {
        return { run: parsed.run, recovered: key === BACKUP_KEY, savedAt: parsed.savedAt };
      }
    } catch {
      // Corrupt entry; try backup
    }
  }
  return null;
}

export function clearRun(customStorage = null) {
  const store = getStorage(customStorage);
  if (!store) return;
  try {
    store.removeItem(SAVE_KEY);
    store.removeItem(BACKUP_KEY);
  } catch {
    // ignore
  }
}

// Multi-slot helpers (Brief Section 12.6)
export function saveRunSlot(slot = 1, runSnapshot, customStorage = null) {
  const s = Math.floor(Number(slot));
  if (s < 1 || s > 3) return { ok: false, reason: 'Invalid save slot.' };
  const store = getStorage(customStorage);
  if (!store) return { ok: false, reason: 'Storage unavailable' };
  const key = `fateforge_slot_${s}_v2`;
  const bak = `${key}_bak`;
  try {
    const prev = store.getItem(key);
    if (prev) store.setItem(bak, prev);
    store.setItem(key, JSON.stringify({ schemaVersion: SCHEMA_VERSION, savedAt: new Date().toISOString(), run: runSnapshot }));
    return { ok: true };
  } catch (err) {
    return { ok: false, reason: String(err) };
  }
}

export function loadRunSlot(slot = 1, customStorage = null) {
  const s = Math.floor(Number(slot));
  if (s < 1 || s > 3) return null;
  const store = getStorage(customStorage);
  if (!store) return null;
  const key = `fateforge_slot_${s}_v2`;
  for (const k of [key, `${key}_bak`]) {
    try {
      const raw = store.getItem(k);
      if (!raw) continue;
      const parsed = JSON.parse(raw);
      if (parsed && parsed.schemaVersion === SCHEMA_VERSION && parsed.run && Array.isArray(parsed.run.units)) {
        return { run: parsed.run, recovered: k !== key, savedAt: parsed.savedAt };
      }
    } catch { /* try backup */ }
  }
  return null;
}

export function listSaveSlots(customStorage = null) {
  return [1, 2, 3].map((slot) => {
    const loaded = loadRunSlot(slot, customStorage);
    return loaded
      ? { slot, exists: true, wave: loaded.run.wave, commanderId: loaded.run.commanderId, mode: loaded.run.mode }
      : { slot, exists: false };
  });
}

export const META_UPGRADES = [
  // Clean 3-Lane Constellation Layout (ZERO overlapping nodes or labels!)
  // Economy Branch (Gold — top lane y=19)
  { id: 'start_gold',      branch: 'economy', req: null,           x: 11, y: 50, short: 'Purse',    name: 'Guild Purse',     cost: 25, desc: 'Start every run with +22 Gold.', bonusShort: '+22 Start Gold' },
  { id: 'start_essence',   branch: 'economy', req: 'start_gold',   x: 34, y: 19, short: 'Flask',    name: 'Aether Flask',    cost: 35, desc: 'Start every run with +2 Shop Essence.', bonusShort: '+2 Start Essence' },
  { id: 'shop_slot',       branch: 'economy', req: 'start_essence',x: 60, y: 19, short: 'Stall',    name: 'Extra Stall',     cost: 45, desc: 'Forge Shop displays 4 offers instead of 3.', bonusShort: '+1 Shop Slot' },
  { id: 'lucky_dividend',  branch: 'economy', req: 'shop_slot',    x: 87, y: 19, short: 'Dividend', name: 'War Dividend',    cost: 55, desc: 'Earn +12 bonus Gold after every wave win.', bonusShort: '+12g/Win' },
  // Combat Branch (Crimson — center lane y=50)
  { id: 'combat_might',    branch: 'combat',  req: 'start_gold',   x: 33, y: 50, short: 'Blades',   name: 'Forged Blades',   cost: 30, desc: 'All allied heroes gain +15% Attack & Magic Power.', bonusShort: '+15% ATK/MAG' },
  { id: 'combat_iron',     branch: 'combat',  req: 'combat_might', x: 52, y: 50, short: 'Mail',     name: 'Tempered Mail',   cost: 40, desc: 'All allied heroes gain +15% Max HP & +10 Armor.', bonusShort: '+15% HP/+10 ARM' },
  { id: 'combat_crit',     branch: 'combat',  req: 'combat_iron',  x: 70, y: 50, short: 'Edge',     name: 'Keen Edge',       cost: 50, desc: 'All allies gain +10% Crit Chance & +25% Crit Damage.', bonusShort: '+10% Crit' },
  { id: 'combat_surge',    branch: 'combat',  req: 'combat_crit',  x: 89, y: 50, short: 'Conduit',  name: 'Forge Conduit',   cost: 60, desc: 'Start battles at 50% Surge & charge Surge 30% faster.', bonusShort: '50% Start Surge' },
  // Tactics Branch (Cyan — bottom lane y=81)
  { id: 'start_nudge',     branch: 'tactics', req: 'start_gold',   x: 33, y: 81, short: 'Nudge',    name: 'Brass Nudge Gear',cost: 30, desc: 'Start every run with +1 Nudge & +1 Rotate charge.', bonusShort: '+1 Nudge/+1 Rot' },
  { id: 'shop_discount',   branch: 'tactics', req: 'start_nudge',  x: 52, y: 81, short: 'Charter',  name: 'Trade Charter',   cost: 45, desc: '15% discount on all Forge Shop prices.', bonusShort: '-15% Shop Cost' },
  { id: 'tactics_cap',     branch: 'tactics', req: 'shop_discount',x: 70, y: 81, short: 'Banner',   name: 'War Banner',      cost: 55, desc: 'Increase squad Army Cap by +1 permanently.', bonusShort: '+1 Army Cap' },
  { id: 'stage_frostveil', branch: 'tactics', req: 'tactics_cap',  x: 89, y: 81, short: 'FrostKey', name: 'Frostveil Key',   cost: 60, desc: 'Start runs with +1 Wild Token & Frostveil access.', bonusShort: '+1 Wild Token' },
];

export function loadMeta(customStorage = null) {
  const store = getStorage(customStorage);
  const empty = {
    runsPlayed: 0,
    wins: 0,
    bestWave: 0,
    embers: 50,
    unlocks: [],
    discoveredUnits: [],
    discoveredEvolutions: [],
    discoveredCores: [],
    discoveredRelics: [],
    discoveredEquipment: [],
    discoveredBosses: [],
    bandagesCollected: 2,
    bandagesRevived: 0,
    discoveredBandage: true,
  };
  if (!store) return empty;
  try {
    const raw = store.getItem(META_KEY);
    if (!raw) return empty;
    const p = JSON.parse(raw);
    if (!p || typeof p !== 'object' || Array.isArray(p)) return empty;
    const strArr = (v) => (Array.isArray(v) ? v.filter((x) => typeof x === 'string') : []);
    return {
      runsPlayed: Math.max(0, Math.floor(Number(p.runsPlayed) || 0)),
      wins: Math.max(0, Math.floor(Number(p.wins) || 0)),
      bestWave: Math.max(0, Math.floor(Number(p.bestWave) || 0)),
      embers: Math.max(0, Math.floor(Number.isFinite(Number(p.embers)) ? Number(p.embers) : empty.embers)),
      unlocks: strArr(p.unlocks),
      achievements: strArr(p.achievements),
      discoveredUnits: strArr(p.discoveredUnits),
      discoveredEvolutions: strArr(p.discoveredEvolutions),
      discoveredCores: strArr(p.discoveredCores),
      discoveredRelics: strArr(p.discoveredRelics),
      discoveredEquipment: strArr(p.discoveredEquipment),
      discoveredBosses: strArr(p.discoveredBosses),
      bandagesCollected: Math.max(0, Math.floor(Number(p.bandagesCollected) || 0)),
      bandagesRevived: Math.max(0, Math.floor(Number(p.bandagesRevived) || 0)),
      discoveredBandage: p.discoveredBandage !== false,
    };
  } catch {
    return empty;
  }
}

export function saveMeta(meta, customStorage = null) {
  const store = getStorage(customStorage);
  if (!store) return;
  try {
    store.setItem(META_KEY, JSON.stringify(meta));
  } catch {
    // ignore
  }
}
