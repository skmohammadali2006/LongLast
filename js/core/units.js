/**
 * FATEFORGE — Unit Factory, Stat Aggregation, Locking, Absorption & Evolution.
 */
import { UNITS, EVOLUTIONS, EQUIPMENT, IMPRINTS, TRAITS, ELEMENTS } from '../data/content.js';

let _uidCounter = 1;

export function syncUidCounter(existingUnits = []) {
  for (const u of existingUnits) {
    const match = /u_(\d+)/.exec(u.uid || '');
    if (match) {
      const n = Number(match[1]);
      if (n >= _uidCounter) _uidCounter = n + 1;
    }
  }
}

export function createUnit(unitId, row = 1, col = null, opts = {}) {
  const def = UNITS[unitId];
  if (!def) throw new Error(`Unknown unitId: ${unitId}`);
  const uid = `u_${_uidCounter++}`;
  const placedCol = col === null ? def.preferredCol : col;
  const isAdvanced = Boolean(opts.advanced);

  return {
    uid,
    baseId: unitId,
    evolutionId: null,
    name: def.name,
    role: def.role,
    faction: def.faction,
    level: 1,
    absorbCount: 0,
    stars: 1,
    locked: false,
    advanced: isAdvanced,
    trait: opts.trait || null,
    element: opts.element || null,
    imprintSlots: isAdvanced ? 2 : 1,
    imprints: [],
    row,
    col: placedCol,
    equipmentId: null,
    bonusStats: { maxHp: 0, attack: 0, armor: 0, resist: 0, attackSpeed: 0, magicPower: 0, critChance: 0 },
    currentHp: def.stats.maxHp,
    readyToEvolve: false,
  };
}

/** Rolls a weighted-rarity Imprint trait when absorbing fodder. */
export function rollImprint(rng) {
  const weights = { common: 45, uncommon: 30, rare: 18, legendary: 7 };
  return rng.weighted(IMPRINTS.map((im) => ({ item: im, weight: weights[im.rarity] || 10 })));
}

/** Computes effective combat stats after Evolution, Stars, Bonus/Absorb stats, Equipment, and Relics. */
export function computeEffectiveStats(unit, relics = []) {
  const base = UNITS[unit?.baseId] || UNITS.vanguard;
  const evo = unit?.evolutionId ? EVOLUTIONS[unit.evolutionId] : null;
  const mult = evo?.statMult || {};
  const eq = unit.equipmentId ? EQUIPMENT[unit.equipmentId] : null;

  const hasRelic = (id) => relics.includes(id);

  // Level/star multiplier (gentle curve so Common carries stay viable)
  const starScale = 1 + (unit.stars - 1) * 0.24;

  // Imprint traits (from absorption)
  const imp = { maxHp: 0, attack: 0, magicPower: 0, armor: 0, attackSpeed: 0, critChance: 0 };
  for (const imId of unit.imprints || []) {
    const def = IMPRINTS.find((x) => x.id === imId);
    if (!def?.bonus) continue;
    for (const [k, v] of Object.entries(def.bonus)) imp[k] = (imp[k] || 0) + v;
  }

  let maxHp = Math.round(
    (base.stats.maxHp * (mult.maxHp || 1) * starScale) + (unit.bonusStats?.maxHp || 0) + (eq?.bonus?.maxHp || 0) + imp.maxHp
  );
  let attack = Math.round(
    (base.stats.attack * (mult.attack || 1) * starScale) + (unit.bonusStats?.attack || 0) + (eq?.bonus?.attack || 0) + imp.attack
  );
  let magicPower = Math.round(
    (base.stats.magicPower * (mult.magicPower || 1) * starScale) + (unit.bonusStats?.magicPower || 0) + imp.magicPower
  );
  let armor = Math.round(
    (base.stats.armor * (mult.armor || 1)) + (unit.bonusStats?.armor || 0) + (eq?.bonus?.armor || 0) + imp.armor
  );
  let resist = Math.round(
    (base.stats.resist * (mult.resist || 1)) + (unit.bonusStats?.resist || 0)
  );
  let attackSpeed = Number(
    (base.stats.attackSpeed * (mult.attackSpeed || 1) * (eq?.bonus?.attackSpeedMult || 1) + (unit.bonusStats?.attackSpeed || 0) + imp.attackSpeed).toFixed(2)
  );
  let critChance = Math.min(
    0.85,
    base.stats.critChance * (mult.critChance || 1) + (unit.bonusStats?.critChance || 0) + (eq?.bonus?.critChance || 0) + imp.critChance
  );
  let critDamage = base.stats.critDamage * (mult.critDamage || 1);
  let dodge = Math.min(0.6, (base.stats.dodge || 0) + (eq?.bonus?.dodge || 0));

  // Global relics
  if (hasRelic('ember_sigil')) {
    attack = Math.round(attack * 1.15);
    magicPower = Math.round(magicPower * 1.15);
  }
  if (hasRelic('whetstone')) {
    critChance = Math.min(0.9, critChance + 0.12);
    critDamage += 0.25;
  }
  if (hasRelic('lifeblood_vial')) {
    maxHp = Math.round(maxHp * 1.12);
  }

  return {
    maxHp,
    attack,
    magicPower,
    armor,
    resist,
    attackSpeed: Math.max(0.35, attackSpeed),
    critChance,
    critDamage,
    dodge,
    range: base.stats.range,
    moveSpeed: base.stats.moveSpeed,
    energyMax: base.stats.energyMax,
  };
}

/** Preview exact gains & losses before committing unit absorption. */
export function previewAbsorb(targetUnit, fodderUnit, hasForgeCore = false) {
  if (!targetUnit || !fodderUnit) return { ok: false, reason: 'Select both units.' };
  if (targetUnit.uid === fodderUnit.uid) return { ok: false, reason: 'A unit cannot absorb itself.' };
  if (fodderUnit.locked) return { ok: false, reason: `${fodderUnit.name} is LOCKED. Unlock it first.` };

  const fodderDef = UNITS[fodderUnit.baseId];
  if (!fodderDef) return { ok: false, reason: 'Invalid fodder unit.' };
  const coreMult = hasForgeCore ? 1.35 : 1.0;
  const sameFamily = targetUnit.baseId === fodderUnit.baseId;
  const familyBonus = sameFamily ? 1.25 : 1.0;
  const mult = coreMult * familyBonus * (1 + (fodderUnit.stars - 1) * 0.45);

  const gain = {
    maxHp: Math.round(fodderDef.stats.maxHp * 0.17 * mult),
    attack: Math.round(fodderDef.stats.attack * 0.21 * mult),
    armor: Math.round(Math.max(1, fodderDef.stats.armor * 0.14 * mult)),
    magicPower: Math.round(fodderDef.stats.magicPower * 0.21 * mult),
    critChance: sameFamily ? 0.025 : 0.01,
    willStarUp: (targetUnit.absorbCount + 1) >= targetUnit.stars * 2 || (sameFamily && targetUnit.stars < 3),
    willUnlockEvolution: !targetUnit.evolutionId && (targetUnit.absorbCount + 1 >= 2 || sameFamily),
  };

  return {
    ok: true,
    gain,
    sameFamily,
    hasForgeCore,
    lostEquipmentId: fodderUnit.equipmentId,
  };
}

export function rollTrait(rng) {
  return rng ? rng.pick(TRAITS) : TRAITS[0];
}

export function rollElement(rng) {
  return rng ? rng.pick(ELEMENTS) : ELEMENTS[0];
}

export function applyAbsorb(targetUnit, fodderUnit, hasForgeCore = false, inventoryEquipment = [], rng = null, mode = 'imprint') {
  const prev = previewAbsorb(targetUnit, fodderUnit, hasForgeCore);
  if (!prev.ok) return prev;

  // Brief Section 6.3 — 4 meaningful absorb choices!
  const statBoost = mode === 'stats' ? 1.55 : 1.0;
  targetUnit.bonusStats.maxHp += Math.round(prev.gain.maxHp * statBoost);
  targetUnit.bonusStats.attack += Math.round(prev.gain.attack * statBoost);
  targetUnit.bonusStats.armor += Math.round(prev.gain.armor * statBoost);
  targetUnit.bonusStats.magicPower += Math.round(prev.gain.magicPower * statBoost);
  targetUnit.bonusStats.critChance += prev.gain.critChance * (mode === 'stats' ? 1.5 : 1.0);
  targetUnit.absorbCount += 1;

  let gainedImprint = null;
  let gainedElement = null;
  if (mode === 'imprint' && rng) {
    const rolled = rollImprint(rng);
    if (!Array.isArray(targetUnit.imprints)) targetUnit.imprints = [];
    const maxSlots = targetUnit.imprintSlots || (targetUnit.advanced ? 2 : 1);
    if (targetUnit.imprints.length < maxSlots && !targetUnit.imprints.includes(rolled.id)) {
      targetUnit.imprints.push(rolled.id);
      gainedImprint = rolled;
    } else if (targetUnit.imprints.length > 0 && !targetUnit.imprints.includes(rolled.id)) {
      targetUnit.imprints[targetUnit.absorbCount % targetUnit.imprints.length] = rolled.id;
      gainedImprint = rolled;
    }
  } else if (mode === 'element') {
    const el = rollElement(rng);
    targetUnit.element = el.id;
    gainedElement = el;
  } else if (mode === 'evolve' && !targetUnit.evolutionId) {
    targetUnit.readyToEvolve = true;
  }

  if (prev.gain.willStarUp && targetUnit.stars < 4) {
    targetUnit.stars += 1;
    targetUnit.level = Math.max(targetUnit.level, targetUnit.stars);
  }
  if (!targetUnit.evolutionId && prev.gain.willUnlockEvolution) {
    targetUnit.readyToEvolve = true;
  }

  if (fodderUnit.equipmentId) {
    inventoryEquipment.push(fodderUnit.equipmentId);
  }

  const newEff = computeEffectiveStats(targetUnit, []);
  targetUnit.currentHp = Math.min(newEff.maxHp, (targetUnit.currentHp || newEff.maxHp) + Math.round(prev.gain.maxHp * statBoost));
  return { ok: true, gain: prev.gain, imprint: gainedImprint, element: gainedElement, mode };
}

export function evolveUnit(unit, evolutionId, relics = []) {
  const evo = EVOLUTIONS[evolutionId];
  if (!evo) return { ok: false, reason: 'Unknown evolution.' };
  if (evo.baseId !== unit.baseId) return { ok: false, reason: 'Invalid evolution branch for this unit.' };
  if (unit.evolutionId) return { ok: false, reason: 'Unit is already evolved.' };

  unit.evolutionId = evolutionId;
  unit.name = evo.name;
  unit.readyToEvolve = false;
  unit.level = Math.max(2, unit.level);
  const eff = computeEffectiveStats(unit, relics);
  unit.currentHp = eff.maxHp;
  return { ok: true, unit, evolution: evo };
}

export function getUnitAbility(unit) {
  if (unit.evolutionId && EVOLUTIONS[unit.evolutionId]) {
    return EVOLUTIONS[unit.evolutionId].ability;
  }
  return UNITS[unit.baseId].ability;
}

export function getUnitColor(unit) {
  if (unit.evolutionId && EVOLUTIONS[unit.evolutionId]) {
    return EVOLUTIONS[unit.evolutionId].color;
  }
  return UNITS[unit.baseId].color;
}
