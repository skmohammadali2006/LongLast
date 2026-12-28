/**
 * FATEFORGE — Custom Hero Forge Studio (Offline-First Persistent Character Creator).
 * Lets players design, customize, color, name, allocate balanced stat points, save,
 * and deploy their own original champions directly into battle!
 */
import { createUnit } from './units.js?v=39';

const STORAGE_KEY = 'fateforge_custom_heroes_v1';

export const CUSTOM_CLASSES = [
  { id: 'vanguard',   label: 'Vanguard',   desc: 'Balanced frontline swordfighter' },
  { id: 'ironclad',   label: 'Ironclad',   desc: 'Heavy tower-shield guardian' },
  { id: 'skirmisher', label: 'Skirmisher', desc: 'Swift ranged bow marksman' },
  { id: 'arcanist',   label: 'Arcanist',   desc: 'High-magic ranged sorceress' },
  { id: 'warg',       label: 'Warg',       desc: 'Fast lifesteal beast striker' },
  { id: 'wisp',       label: 'Wisp',       desc: 'Radiant support & healer' },
];

export const CUSTOM_ELEMENTS = [
  { id: '',      label: 'Steel', color: '#cbd5e1', desc: 'Pure physical focus' },
  { id: 'fire',  label: 'Fire',  color: '#f97316', desc: 'Inflicts Burn DoT' },
  { id: 'frost', label: 'Frost', color: '#38bdf8', desc: 'Chills & slows foes' },
  { id: 'venom', label: 'Venom', color: '#a855f7', desc: 'Stacks armor-piercing Poison' },
];

export const CUSTOM_TRAITS = [
  { id: 'loyal',       label: 'Loyal',       desc: '+12% ARM & +10% HP beside allies' },
  { id: 'bloodthirsty',label: 'Fierce',      desc: '+10% ATK on every kill' },
  { id: 'protective',  label: 'Guardian',    desc: '+25 Shield to weakest ally at start' },
  { id: 'greedy',      label: 'Opportunist', desc: '+ATK scaling with your Gold' },
  { id: 'unstable',    label: 'Wildcard',    desc: '80%–120% erratic hit swings' },
  { id: 'cowardly',    label: 'Fleetfoot',   desc: '+30% speed when below 50% HP' },
];

export const CUSTOM_COLORS = [
  '#f6cf5e', '#38bdf8', '#fb7185', '#4ade80', '#a855f7', '#f97316', '#f4eedb', '#1e293b',
];

export const CUSTOM_CRESTS = ['★', '⚔', '🛡', '♛', '◆', '☾'];
export const MAX_STAT_POINTS = 10;

let _memHeroes = [];

function getStore(custom) {
  if (custom) return custom;
  try {
    if (typeof localStorage !== 'undefined') return localStorage;
  } catch { /* ignore */ }
  return null;
}

export function loadCustomHeroes(customStore = null) {
  const store = getStore(customStore);
  if (!store) return customStore ? [] : [..._memHeroes];
  try {
    const raw = store.getItem(STORAGE_KEY);
    if (!raw) return customStore ? [] : [..._memHeroes];
    const list = JSON.parse(raw);
    if (Array.isArray(list)) {
      if (!customStore) _memHeroes = list;
      return list;
    }
    return customStore ? [] : [..._memHeroes];
  } catch {
    return customStore ? [] : [..._memHeroes];
  }
}

export function saveCustomHeroes(list, customStore = null) {
  const clipped = list.slice(0, 12);
  if (!customStore) _memHeroes = [...clipped];
  const store = getStore(customStore);
  if (!store) return;
  try {
    store.setItem(STORAGE_KEY, JSON.stringify(clipped));
  } catch { /* keep in-memory copy safely */ }
}

export function saveCustomHero(hero, customStore = null) {
  const name = String(hero?.name || '').trim();
  if (name.length < 2 || name.length > 18) {
    return { ok: false, reason: 'Hero name must be 2–18 characters.' };
  }
  const baseId = CUSTOM_CLASSES.some((c) => c.id === hero.baseId) ? hero.baseId : 'vanguard';
  const stats = {
    hp: Math.max(0, Math.min(MAX_STAT_POINTS, Math.floor(Number(hero.stats?.hp) || 0))),
    atk: Math.max(0, Math.min(MAX_STAT_POINTS, Math.floor(Number(hero.stats?.atk) || 0))),
    arm: Math.max(0, Math.min(MAX_STAT_POINTS, Math.floor(Number(hero.stats?.arm) || 0))),
    spd: Math.max(0, Math.min(MAX_STAT_POINTS, Math.floor(Number(hero.stats?.spd) || 0))),
  };
  const used = stats.hp + stats.atk + stats.arm + stats.spd;
  if (used > MAX_STAT_POINTS) {
    return { ok: false, reason: `Allocate at most ${MAX_STAT_POINTS} stat points.` };
  }

  const list = loadCustomHeroes(customStore);
  const id = hero.id || `ch_${Date.now()}`;
  const entry = {
    id,
    name,
    baseId,
    element: hero.element || '',
    trait: hero.trait || 'loyal',
    primary: hero.primary || '#f6cf5e',
    secondary: hero.secondary || '#38bdf8',
    crest: hero.crest || '★',
    stats,
  };
  const idx = list.findIndex((h) => h.id === id);
  if (idx >= 0) list[idx] = entry;
  else list.unshift(entry);
  saveCustomHeroes(list, customStore);
  return { ok: true, hero: entry, list };
}

export function deleteCustomHero(heroId, customStore = null) {
  const list = loadCustomHeroes(customStore).filter((h) => h.id !== heroId);
  saveCustomHeroes(list, customStore);
  return list;
}

/** Instantiates a saved custom hero as a real playable combat unit! */
export function buildCustomUnit(hero, row = 1, col = 1) {
  const u = createUnit(hero.baseId || 'vanguard', row, col, {
    advanced: true,
    trait: hero.trait || 'loyal',
    element: hero.element || null,
  });
  u.name = hero.name;
  u.customHeroId = hero.id;
  u.customColors = [hero.primary || '#f6cf5e', hero.secondary || '#38bdf8'];
  u.customCrest = hero.crest || '★';
  const st = hero.stats || {};
  u.bonusStats.maxHp += (st.hp || 0) * 28;
  u.bonusStats.attack += (st.atk || 0) * 5;
  u.bonusStats.magicPower += (st.atk || 0) * 5;
  u.bonusStats.armor += (st.arm || 0) * 4;
  u.bonusStats.attackSpeed += Number(((st.spd || 0) * 0.05).toFixed(2));
  u.currentHp += (st.hp || 0) * 28;
  return u;
}
