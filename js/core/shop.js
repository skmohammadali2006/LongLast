/**
 * LongLast — Between-Wave Forge Shop & Deferrable Contracts.
 */
import { CORES, RELICS, EQUIPMENT, UNITS } from '../data/content.js';

export function generateShopOffers(state, rng, opts = {}) {
  const { extraSlot = false, discountMult = 1.0 } = opts;
  const price = (base) => Math.max(12, Math.round(base * discountMult));
  const offers = [];
  const used = new Set();

  const pool = [];
  for (const c of Object.values(CORES)) {
    if (!state.cores.includes(c.id)) {
      pool.push({ type: 'core', id: c.id, name: c.name, rarity: 'rare', color: c.color, desc: c.desc, cost: price(68), weight: 10 });
    }
  }
  for (const r of Object.values(RELICS)) {
    if (!state.relics.includes(r.id)) {
      pool.push({ type: 'relic', id: r.id, name: r.name, rarity: r.rarity, color: r.color, desc: r.desc, cost: price(48), weight: 12 });
    }
  }
  for (const e of Object.values(EQUIPMENT)) {
    pool.push({ type: 'equipment', id: e.id, name: e.name, rarity: e.rarity, color: e.color, desc: e.desc, cost: price(38), weight: 11 });
  }
  pool.push({ type: 'nudge', id: 'nudge_pack', name: '+2 Nudges', rarity: 'common', color: '#38bdf8', desc: 'Gain +2 Reel Nudge charges.', cost: price(24), weight: 10 });
  pool.push({ type: 'bandage', id: 'bandage_pair', name: '+2 Bandages', rarity: 'common', color: '#4ade80', desc: 'Health Bandages to revive or heal heroes mid-fight.', cost: price(26), weight: 12 });
  pool.push({ type: 'wild', id: 'wild_tok', name: 'Wild Token', rarity: 'uncommon', color: '#e879f9', desc: 'Gain +1 Wild Conversion token.', cost: price(30), weight: 9 });

  const targetCount = extraSlot ? 4 : 3;
  let guard = 0;
  while (offers.length < targetCount && pool.length && guard < 40) {
    guard++;
    const avail = pool.filter((p) => !used.has(`${p.type}:${p.id}`));
    if (!avail.length) break;
    const pick = rng.weighted(avail.map((item) => ({ item, weight: item.weight })));
    used.add(`${pick.type}:${pick.id}`);
    offers.push({ ...pick, bought: false });
  }

  // Separate deferrable Mercenary Contract offer
  const unitId = rng.pick(Object.keys(UNITS));
  const uDef = UNITS[unitId];
  const contract = {
    id: `contract_${unitId}_${state.wave}`,
    unitId,
    name: `${uDef.name} Contract`,
    cost: price(32),
    color: uDef.color,
    desc: `Recruit an Advanced ${uDef.name} (2 Imprint slots) now, or tap Later to hold it.`,
    accepted: false,
  };

  return { offers, contract };
}
