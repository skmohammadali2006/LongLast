/**
 * LongLast — Post-Wave Reward Generator (deduplicated, seeded).
 */
import { CORES, RELICS, EQUIPMENT, UNITS } from '../data/content.js';

export function generateRewardChoices(state, rng) {
  const pool = [];

  // Cores (rare & run-defining)
  for (const core of Object.values(CORES)) {
    if (!state.cores.includes(core.id)) {
      pool.push({
        type: 'core',
        id: core.id,
        name: core.name,
        rarity: 'rare',
        color: core.color,
        desc: core.desc,
        weight: state.wave === 1 ? 18 : 12,
      });
    }
  }

  // Relics
  for (const relic of Object.values(RELICS)) {
    if (!state.relics.includes(relic.id)) {
      pool.push({
        type: 'relic',
        id: relic.id,
        name: relic.name,
        rarity: relic.rarity,
        color: relic.color,
        desc: relic.desc,
        weight: 10,
      });
    }
  }

  // Equipment (can hold duplicates across different units)
  for (const eq of Object.values(EQUIPMENT)) {
    pool.push({
      type: 'equipment',
      id: eq.id,
      name: eq.name,
      rarity: eq.rarity,
      color: eq.color,
      desc: eq.desc,
      weight: 9,
    });
  }

  // Utility bundles (always useful even late run)
  pool.push({
    type: 'bundle',
    id: 'forge_cache',
    name: 'Forge Cache',
    rarity: 'common',
    color: '#f3c969',
    desc: '+45 Gold, +1 Reroll, +1 Wild Token & +1 Bandage.',
    weight: 7,
  });

  pool.push({
    type: 'bandage',
    id: 'bandage_pack',
    name: 'Health Bandage Pack',
    rarity: 'common',
    color: '#4ade80',
    desc: '+3 Health Bandages to revive fallen heroes in battle (+15% squad heal).',
    weight: 11,
  });

  const unitIds = Object.keys(UNITS);
  const pickedUnit = rng.pick(unitIds);
  pool.push({
    type: 'unit_recruit',
    id: pickedUnit,
    name: `Summon ${UNITS[pickedUnit].name}`,
    rarity: 'uncommon',
    color: UNITS[pickedUnit].color,
    desc: `Recruit a ${UNITS[pickedUnit].name} directly (+2 Shards if your roster is full).`,
    weight: 8,
  });

  // Draw up to 3 distinct choices
  const choices = [];
  const usedKeys = new Set();
  let safety = 0;
  while (choices.length < 3 && pool.length > 0 && safety < 50) {
    safety++;
    const avail = pool.filter((p) => !usedKeys.has(`${p.type}:${p.id}`));
    if (!avail.length) break;
    const pick = rng.weighted(avail.map((item) => ({ item, weight: item.weight })));
    usedKeys.add(`${pick.type}:${pick.id}`);
    choices.push(pick);
  }

  return choices;
}
