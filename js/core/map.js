/**
 * FATEFORGE — Branching World Map, Unit Bonding & Fate Debt Pacts.
 */
import { BONDS, RIVALS } from '../data/content.js';

export const DEBT_PACTS = [
  { id: 'debt_gold', name: 'Gilded Loan', desc: '+50 Gold immediately. Adds +20% Fate Debt.', gold: 50, debt: 0.2 },
  { id: 'debt_rerolls', name: 'Borrowed Time', desc: '+2 Reroll charges. Adds +12% Fate Debt.', rerolls: 2, debt: 0.12 },
  { id: 'debt_wild', name: 'Void Wild', desc: '+1 Wild Token. Adds +18% Fate Debt.', wildTokens: 1, debt: 0.18 },
];

/** Detects all active orthogonal Unit Bonds on the 5x3 grid. */
export function computeActiveBonds(units) {
  const links = [];
  const usedPairs = new Set();

  for (let i = 0; i < units.length; i++) {
    for (let j = i + 1; j < units.length; j++) {
      const a = units[i];
      const b = units[j];
      if (Math.abs(a.row - b.row) + Math.abs(a.col - b.col) !== 1) continue;
      for (const bond of BONDS) {
        const [p1, p2] = bond.pair;
        if ((a.baseId === p1 && b.baseId === p2) || (a.baseId === p2 && b.baseId === p1)) {
          const key = `${bond.id}:${a.uid}:${b.uid}`;
          if (!usedPairs.has(key)) {
            usedPairs.add(key);
            links.push({ bond, a, b });
          }
        }
      }
    }
  }
  return links;
}

/** Generates 3 branching map locations after milestone waves (2, 4, 6). */
export function generateMapChoices(wave, rng) {
  const nodes = [
    {
      id: 'shrine',
      name: 'Ancient Shrine',
      color: '#4ade80',
      tag: 'BLESSING',
      desc: 'Heal all allies to 100% HP and grant +15% Max HP to your strongest carry.',
    },
    {
      id: 'merchant',
      name: 'Forge Merchant',
      color: '#f3c969',
      tag: 'TRADE',
      desc: 'Spend 35g for a random Relic or Core (or leave with +1 Reroll free).',
    },
    {
      id: 'altar',
      name: 'Corrupted Altar',
      color: '#ef4444',
      tag: 'HIGH RISK',
      desc: 'Accept +22% Fate Debt to immediately claim a random Core or Rare Gear + 40g!',
    },
    {
      id: 'vault',
      name: 'Treasure Vault',
      color: '#4cc9f0',
      tag: 'SUPPLY',
      desc: 'Claim +55 Gold, +1 Reroll charge, and +1 Wild Token safely.',
    },
    {
      id: 'rival',
      name: `Rival: ${rng.pick(RIVALS).name}`,
      color: '#f59e0b',
      tag: 'ELITE DUEL',
      desc: 'Face a rival commander squad next wave for +65 Gold & +2 Essence!',
    },
  ];
  const out = [];
  const pool = [...nodes];
  while (out.length < 3 && pool.length) {
    const idx = rng.int(0, pool.length - 1);
    out.push(pool.splice(idx, 1)[0]);
  }
  return out;
}

/** Builds Boss Rush wave sequence (all 5 original Bosses back-to-back!). */
export function buildBossRushWave(waveNum) {
  const order = ['gatebreaker', 'ash_colossus', 'mirror_queen', 'time_warden', 'reel_eater'];
  const biomes = ['ashen_sanctum', 'redrock_canyon', 'deep_cavern', 'frostveil_citadel', 'frostveil_citadel'];
  const names = ['Gatebreaker', 'Ash Colossus', 'Mirror Queen', 'Time Warden', 'Reel Eater'];
  const idx = Math.min(4, Math.max(0, waveNum - 1));
  const isFinal = waveNum >= 5;
  const bossId = order[idx];
  const scale = Number((1.15 + idx * 0.4).toFixed(2));
  return {
    wave: waveNum,
    biome: biomes[idx],
    name: `${isFinal ? 'FINAL ' : ''}BOSS ${waveNum}/5: ${names[idx]}`,
    isJudgment: true,
    isBoss: true,
    goldReward: 95 + waveNum * 20,
    rerollReward: 2,
    scale,
    spawns: [
      { id: bossId, row: 1, col: 4, isBoss: true },
      { id: idx >= 2 ? 'ember_mender' : 'obsidian_guard', row: 0, col: 4 },
      { id: idx >= 3 ? 'rift_caller' : 'cinder_bolt', row: 2, col: 4 },
    ],
    preview: `Boss Rush Tier ${waveNum}/5.`,
  };
}

/** Deterministic daily challenge seed + rotating rule modifier based on UTC YYYY-MM-DD. */
export function getDailyChallenge(dateObj = new Date()) {
  const key = dateObj.toISOString().slice(0, 10);
  const rules = [
    { id: 'double_wild', name: 'Aether Storm', desc: 'Start with +2 Wild Tokens & Echo Core.' },
    { id: 'pack_hunt', name: 'Wild Pack', desc: 'Start with Warg + Pack Core.' },
    { id: 'blood_pact', name: 'Crimson Trial', desc: 'Start with Blood Core & +40g.' },
    { id: 'no_reroll', name: 'Iron Odds', desc: '0 starting Rerolls, +55g.' },
  ];
  let sum = 0;
  for (let i = 0; i < key.length; i++) sum += key.charCodeAt(i) * (i + 1);
  return { seed: `DAILY-${key}`, date: key, rule: rules[sum % rules.length] };
}

/** Deterministic per-level escalation factor strictly in [1.10, 1.20] (+10% to +20% harder every level!). */
export function getInfiniteStepMult(waveNum) {
  const n = Number(waveNum);
  if (!Number.isFinite(n) || n <= 1) return 1.0;
  const pct = 10 + ((Math.floor(n) * 7 + 3) % 11); // 10..20% deterministic
  return 1 + pct / 100;
}

/** Compounding difficulty scale across infinite levels (Level 1 = 1.00, each next level is +10% to +20% harder). */
export function getInfiniteScale(waveNum) {
  const n = Number(waveNum);
  if (!Number.isFinite(n) || n <= 1) return 1.0;
  let scale = 1.0;
  const target = Math.max(1, Math.min(250, Math.floor(n)));
  for (let w = 2; w <= target; w++) {
    scale *= getInfiniteStepMult(w);
  }
  return Number(scale.toFixed(2));
}

/** Builds an infinite escalating wave for ANY level (1, 2, 3, ... ∞) where each level is 10–20% harder! */
export function buildEndlessWave(waveNum, preferredBiome = null) {
  const n = Number(waveNum);
  const lvl = Number.isFinite(n) ? Math.max(1, Math.floor(n)) : 1;
  const stepMult = getInfiniteStepMult(lvl);
  const stepPct = Math.round((stepMult - 1) * 100);
  const scale = getInfiniteScale(lvl);
  const isBoss = lvl % 4 === 0;
  const biomeOrder = ['ashen_sanctum', 'deep_cavern', 'redrock_canyon', 'frostveil_citadel'];
  const biome = (preferredBiome && lvl <= 3) ? preferredBiome : biomeOrder[Math.floor((lvl - 1) / 3) % biomeOrder.length];
  const bossOrder = ['gatebreaker', 'mirror_queen', 'ash_colossus', 'time_warden', 'reel_eater'];
  const bossId = bossOrder[Math.floor((lvl / 4 - 1)) % bossOrder.length];
  const enemyPool = ['ash_crawler', 'obsidian_guard', 'cinder_bolt', 'shade_blade', 'null_hexer', 'ember_mender', 'rift_caller', 'shard_mimic'];
  const count = Math.min(8, 3 + Math.floor(lvl / 2));
  const spawns = isBoss
    ? [
        { id: bossId, row: 1, col: 4, isBoss: true },
        { id: enemyPool[lvl % enemyPool.length], row: 0, col: 4 },
        { id: enemyPool[(lvl + 2) % enemyPool.length], row: 2, col: 4 },
      ]
    : Array.from({ length: count }, (_, i) => ({
        id: enemyPool[(i + lvl) % enemyPool.length],
        row: i % 3,
        col: i < 2 ? 3 : 4,
      }));
  return {
    wave: lvl,
    biome,
    name: isBoss ? `∞ BOSS LV${lvl}` : `∞ Level ${lvl}`,
    isJudgment: isBoss,
    isBoss,
    stepPct,
    goldReward: Math.round(40 + lvl * 9),
    rerollReward: isBoss ? 2 : 1,
    scale,
    spawns,
    preview: `Tier ${lvl} (+${stepPct}% vs Lv${Math.max(1, lvl - 1)} · ×${scale})`,
  };
}
