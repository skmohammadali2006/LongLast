/**
 * LongLast — Deterministic Fixed-Timestep Combat Engine.
 * Grid: 5 columns (0..4) x 3 rows (0..2).
 *   Cols 0..2 = Player deployment side (Back / Mid / Front)
 *   Cols 3..4 = Enemy approach side
 *   Fixed tick: DT = 0.05s (20 ticks/sec) for reproducible simulation & headless tests.
 */
import { ENEMIES, BOSSES, EQUIPMENT, EVOLUTIONS, BIOMES } from '../data/content.js';
import { computeEffectiveStats, getUnitAbility, getUnitColor } from './units.js';
import { computeActiveBonds } from './map.js';

export const DT = 0.05;
export const COLS = 5;
export const ROWS = 3;

function calcMitigatedDamage(raw, defense, isMagic = false) {
  if (raw <= 0) return 0;
  const effDef = Math.max(0, defense);
  return Math.max(1, Math.round(raw * (100 / (100 + effDef))));
}

function dist(a, b) {
  return Math.hypot(a.x - b.x, a.y - b.y);
}

/** Computes a single unit's combat Power rating from its effective stats. */
export function computeUnitPower(u) {
  if (!u) return 0;
  const hp = Math.max(0, Number(u.maxHp) || 0);
  const off = Math.max(Number(u.attack) || 0, Number(u.magicPower) || 0);
  const def = (Number(u.armor) || 0) + (Number(u.resist) || 0);
  const spd = Math.max(0.25, Number(u.attackSpeed) || 1);
  const crit = Math.max(0, Math.min(1, Number(u.critChance) || 0));
  return Math.round(hp * 0.30 + off * 4.6 + def * 2.2 + spd * 36 + crit * 130);
}

export function computeArmyPower(list = []) {
  return list.reduce((sum, u) => sum + computeUnitPower(u), 0);
}

/** Creates a self-contained deterministic combat simulation snapshot. */
export function createCombatSim(playerUnits, waveDef, relics, rng, options = {}) {
  const { overclockDebt = 0, order = 'balanced', cores = [], destinyMod = null, fateDebt = 0, gold = 0, metaUnlocks = [], morale = 0, runLevel = 1, equippedSword = null } = options;
  const swAtk = Number(equippedSword?.atk) || 0;
  const swMag = Number(equippedSword?.mag) || 0;
  const swSpd = Number(equippedSword?.spd) || 0;
  const swCrit = Number(equippedSword?.crit) || 0;
  const swBurn = Number(equippedSword?.burn) || 0;
  const hasMight = metaUnlocks.includes('combat_might');
  const hasIron  = metaUnlocks.includes('combat_iron');
  const hasCrit  = metaUnlocks.includes('combat_crit');
  const hasSurge = metaUnlocks.includes('combat_surge');
  const activeSkills = [];
  if (hasMight) activeSkills.push('+15% ATK/MAG');
  if (hasIron) activeSkills.push('+15% HP/+10 ARM');
  if (hasCrit) activeSkills.push('+10% Crit/+25% DMG');
  if (hasSurge) activeSkills.push('50% Surge/+30% Charge');

  // Detect Live Active Squad Synergies (real in-combat effects!)
  const fams = new Set(playerUnits.map((u) => u.baseId));
  const elems = new Set(playerUnits.map((u) => u.element).filter(Boolean));
  const rangedCnt = playerUnits.filter((u) => u.baseId === 'skirmisher' || u.baseId === 'arcanist').length;
  const wargCnt = playerUnits.filter((u) => u.baseId === 'warg').length;
  const activeSynergies = [];
  if (elems.has('fire') && elems.has('frost')) activeSynergies.push('Thermal Shock');
  if (elems.has('fire') && elems.has('venom')) activeSynergies.push('Toxic Blaze');
  if (fams.has('ironclad') && fams.has('wisp')) activeSynergies.push('Bastion Choir');
  if (rangedCnt >= 2) activeSynergies.push('Crossfire');
  if (wargCnt >= 2) activeSynergies.push('Pack Frenzy');
  if (fams.size >= 3) activeSynergies.push('Grand Legion');

  const moraleMult = 1 + Math.max(-0.12, Math.min(0.24, (morale || 0) * 0.01));
  const levelMult = 1 + Math.max(0, (runLevel || 1) - 1) * 0.04;
  const biome = BIOMES[waveDef.biome] || BIOMES.ashen_sanctum;
  const debtScale = relics.includes('debt_seal') ? 0.55 : 1.0;
  const totalDebt = (overclockDebt + fateDebt) * debtScale;
  const enemyScale = (waveDef.scale || 1) * (1 + totalDebt);

  // Detect active orthogonal Unit Bonds
  const bondLinks = computeActiveBonds(playerUnits);
  const bondByUid = new Map();
  for (const link of bondLinks) {
    for (const u of [link.a, link.b]) {
      if (!bondByUid.has(u.uid)) bondByUid.set(u.uid, []);
      bondByUid.get(u.uid).push(link.bond.id);
    }
  }

  const usedAllyCells = new Set();
  const allies = playerUnits.map((u) => {
    let spawnCol = Math.max(0, Math.min(2, Math.round(u.col ?? 1)));
    let spawnRow = Math.max(0, Math.min(2, Math.round(u.row ?? 1)));
    if (usedAllyCells.has(`${spawnCol}:${spawnRow}`)) {
      outer: for (const cc of [2, 1, 0]) {
        for (const rr of [1, 0, 2]) {
          if (!usedAllyCells.has(`${cc}:${rr}`)) { spawnCol = cc; spawnRow = rr; break outer; }
        }
      }
    }
    usedAllyCells.add(`${spawnCol}:${spawnRow}`);
    const eff = computeEffectiveStats(u, relics);
    const adjacentAlly = playerUnits.some(
      (o) => o.uid !== u.uid && Math.abs(o.row - u.row) + Math.abs(o.col - u.col) === 1
    );
    const eq = u.equipmentId ? EQUIPMENT[u.equipmentId] : null;
    const evo = u.evolutionId ? EVOLUTIONS[u.evolutionId] : null;
    const uBonds = bondByUid.get(u.uid) || [];

    let maxHp = eff.maxHp;
    let attack = eff.attack;
    let magicPower = eff.magicPower;
    let armor = adjacentAlly ? Math.round(eff.armor * 1.08) : eff.armor;
    let attackSpeed = eff.attackSpeed;
    let critChance = eff.critChance;
    let critDamage = eff.critDamage;
    let range = eff.range;

    // Unit Bonding bonuses
    if (uBonds.includes('guardian')) { armor = Math.round(armor * 1.12); maxHp = Math.round(maxHp * 1.1); }
    if (uBonds.includes('arcane_volley')) { attackSpeed *= 1.15; critChance = Math.min(0.95, critChance + 0.1); }
    if (uBonds.includes('sun_steel')) { attack = Math.round(attack * 1.14); magicPower = Math.round(magicPower * 1.14); }
    if (uBonds.includes('iron_rain')) { critDamage += 0.18; armor += 10; }
    if (uBonds.includes('hunter')) { critChance = Math.min(0.95, critChance + 0.15); attackSpeed *= 1.12; }
    if (uBonds.includes('spirit_link')) { magicPower = Math.round(magicPower * 1.2); }

    // Biome combat bonuses (all 8 arenas have real tactical impact!)
    if (biome.id === 'deep_cavern' && (u.role === 'mage' || u.baseId === 'wisp')) {
      magicPower = Math.round(magicPower * 1.1);
    } else if (biome.id === 'sky_citadel') {
      attackSpeed *= 1.1;
      critChance = Math.min(0.95, critChance + 0.12);
    } else if (biome.id === 'sunken_sanctum' && (u.role === 'mage' || u.baseId === 'wisp')) {
      magicPower = Math.round(magicPower * 1.15);
    } else if (biome.id === 'obsidian_caldera' && range <= 1.6) {
      attack = Math.round(attack * 1.12);
    } else if (biome.id === 'starlight_nexus') {
      critChance = Math.min(0.95, critChance + 0.08);
      critDamage += 0.2;
    }

    // Pack Core (beast boost) & Equipment range boost
    if (cores.includes('pack_core') && u.baseId === 'warg') {
      attack = Math.round(attack * 1.22);
      attackSpeed *= 1.22;
    }
    if (eq?.effect === 'range_boost') range += 1;

    // Blood Core trade-off
    if (cores.includes('blood_core')) {
      maxHp = Math.max(40, Math.round(maxHp * 0.88));
      attack = Math.round(attack * 1.3);
      magicPower = Math.round(magicPower * 1.3);
    }
    // Nature / Chaos / Dominion Cores (brief Section 8.1)
    if (cores.includes('nature_core') && (u.baseId === 'warg' || u.baseId === 'wisp')) {
      maxHp = Math.round(maxHp * 1.15);
    }
    if (cores.includes('chaos_core')) critDamage += 0.25;
    if (cores.includes('dominion_core') && bondLinks.length > 0) {
      const bonus = 1 + bondLinks.length * 0.1;
      attack = Math.round(attack * bonus);
      magicPower = Math.round(magicPower * bonus);
    }

    // Personality Traits (brief Section 6.4)
    const trait = u.trait || null;
    if (trait === 'greedy' && gold > 0) {
      attack = Math.round(attack * (1 + Math.min(0.25, Math.floor(gold / 12) * 0.01)));
    }
    if (trait === 'loyal' && adjacentAlly) { armor = Math.round(armor * 1.12); maxHp = Math.round(maxHp * 1.1); }
    if (order === 'protect') armor = Math.round(armor * 1.18);

    // Skill Tree Permanent Combat Perks!
    if (hasMight) {
      attack = Math.round(attack * 1.15);
      magicPower = Math.round(magicPower * 1.15);
    }
    if (hasIron) {
      maxHp = Math.round(maxHp * 1.15);
      armor += 10;
    }
    if (hasCrit) {
      critChance = Math.min(0.95, critChance + 0.10);
      critDamage += 0.25;
    }

    // Equipped Store Sword bonuses!
    if (swAtk) attack += swAtk;
    if (swMag) magicPower += swMag;
    if (swSpd) attackSpeed *= (1 + swSpd);
    if (swCrit) critChance = Math.min(0.95, critChance + swCrit);

    // Live Morale & In-Run Level Scaling!
    attack = Math.round(attack * moraleMult * levelMult);
    magicPower = Math.round(magicPower * moraleMult * levelMult);
    maxHp = Math.round(maxHp * levelMult);
    if (morale > 0) attackSpeed = Number((attackSpeed * (1 + Math.min(0.12, morale * 0.005))).toFixed(2));

    // Active Live Synergy Combos!
    let startShield = 0;
    if (activeSynergies.includes('Grand Legion')) { maxHp = Math.round(maxHp * 1.1); attack = Math.round(attack * 1.1); magicPower = Math.round(magicPower * 1.1); }
    if (activeSynergies.includes('Bastion Choir')) { maxHp = Math.round(maxHp * 1.12); startShield += 20; }
    if (activeSynergies.includes('Crossfire') && range > 1) { attackSpeed *= 1.12; }
    if (activeSynergies.includes('Pack Frenzy') && u.baseId === 'warg') { attack = Math.round(attack * 1.14); }
    if (activeSynergies.includes('Thermal Shock')) { critDamage += 0.2; }

    // Destiny Engine modifier
    if (destinyMod === 'overdrive') {
      attack = Math.round(attack * 1.35);
      magicPower = Math.round(magicPower * 1.35);
      maxHp = Math.max(40, Math.round(maxHp * 0.82));
    } else if (destinyMod === 'horizon' && range > 1) {
      range += 2;
      critChance = Math.min(0.95, critChance + 0.15);
    } else if (destinyMod === 'crucible') {
      critDamage += 0.45;
    }

    return {
      uid: u.uid,
      team: 'ally',
      baseId: u.baseId,
      evolutionId: u.evolutionId,
      name: u.name,
      role: u.role,
      stars: u.stars,
      color: getUnitColor(u),
      x: spawnCol,
      y: spawnRow,
      homeCol: spawnCol,
      homeRow: spawnRow,
      hp: Math.round(Math.min(maxHp, Math.max(Math.round(maxHp * 0.45), u.currentHp || maxHp)) * 1.65),
      maxHp: Math.round(maxHp * 1.65),
      shield: startShield,
      attack,
      magicPower,
      armor,
      resist: eff.resist,
      attackSpeed: Number((attackSpeed * 0.80).toFixed(2)),
      critChance,
      critDamage,
      dodge: eff.dodge,
      range,
      moveSpeed: eff.moveSpeed * (biome.id === 'sky_citadel' ? 1.1 : biome.enemyMoveMult),
      energy: 20 + (hasSurge ? 25 : 0) + (cores.includes('chrono_core') ? 35 : 0) + (uBonds.includes('spirit_link') ? 15 : 0) + (biome.id === 'starlight_nexus' ? 25 : 0),
      energyMax: eff.energyMax,
      energyMult: hasSurge ? 1.3 : 1.0,
      atkTimer: rng.next() * 0.25,
      ability: getUnitAbility(u),
      eqEffect: eq?.effect || null,
      trait,
      element: u.element || null,
      customColors: u.customColors || null,
      customCrest: u.customCrest || null,
      passive: evo?.passive || (u.baseId === 'warg' ? 'lifesteal' : null),
      statuses: { burn: 0, burnTimer: 0, poisonStacks: 0, poisonTimer: 0, hasteTimer: 0, armorBuffTimer: 0, chillTimer: 0, silenceTimer: 0 },
      alive: true,
      damageDealt: 0,
      healingDone: 0,
      kills: 0,
      flashTimer: 0,
      moveTarget: null,
      holdPosTimer: 0,
      activeTileBuff: null,
    };
  });

  // Protective trait: grant +25 shield to lowest-HP ally on battle start
  for (const a of allies) {
    if (a.trait === 'protective') {
      const low = [...allies].sort((x, y) => x.maxHp - y.maxHp)[0];
      if (low) low.shield += 25;
    }
  }

  let eCounter = 1;
  const spawnsList = [...waveDef.spawns];
  // Fate Debt Hunter penalty when totalDebt >= 0.30 (dedicated backline assassin!)
  if (totalDebt >= 0.3) {
    spawnsList.push({ id: 'shade_blade', row: 1, col: 4 });
  }

  const enemies = spawnsList.map((sp) => {
    const def = sp.isBoss ? (BOSSES[sp.id] || BOSSES.gatebreaker) : ENEMIES[sp.id];
    const s = def.stats;
    const hpPace = sp.isBoss ? 2.1 : 1.65;
    // JS boss base stats already escalate (2250..5600 HP, 54..96 ATK); add gentle wave + debt scaling!
    const hpMult = sp.isBoss ? (1 + totalDebt + Math.max(0, enemyScale - 1) * 0.10) : enemyScale;
    const atkMult = sp.isBoss ? (1 + totalDebt * 0.6 + Math.max(0, enemyScale - 1) * 0.08) : Math.max(1, 0.55 + enemyScale * 0.52);
    const tierDefBonus = Math.min(35, Math.round(Math.max(0, enemyScale - 1) * 4));
    const maxHp = Math.round(s.maxHp * hpMult * hpPace);
    const attack = Math.round(s.attack * atkMult);
    return {
      uid: `e_${eCounter++}`,
      team: 'enemy',
      enemyId: def.id,
      name: def.name,
      archetype: def.archetype,
      color: def.color,
      isBoss: Boolean(sp.isBoss),
      x: Math.max(0, Math.min(COLS - 1, sp.col + (rng.next() * 0.16 - 0.08))),
      y: Math.max(0, Math.min(ROWS - 1, sp.row)),
      hp: maxHp,
      maxHp,
      shield: 0,
      attack,
      magicPower: 0,
      armor: s.armor + tierDefBonus,
      resist: s.resist + tierDefBonus,
      attackSpeed: s.attackSpeed * 0.80 * (destinyMod === 'glacial' ? 0.78 : 1.0),
      critChance: s.critChance,
      critDamage: s.critDamage,
      dodge: 0,
      range: s.range,
      moveSpeed: s.moveSpeed * biome.enemyMoveMult * (biome.id === 'frostveil_citadel' ? 0.9 : 1.0),
      atkTimer: 0.35 + rng.next() * 0.25,
      statuses: { burn: 0, burnTimer: 0, poisonStacks: 0, poisonTimer: 0, hasteTimer: 0, armorBuffTimer: 0, chillTimer: 0, silenceTimer: 0 },
      alive: true,
      flashTimer: 0,
      bossPhase: 1,
      enemySkillTimer: def.archetype === 'Healer' ? 2.6 : def.archetype === 'Summoner' ? 4.8 : 999,
      slamTimer: sp.isBoss ? 3.5 : 999,
      telegraphActive: false,
      telegraphTimer: 0,
      telegraphRows: [],
      summonedPhase2: false,
    };
  });

  // Adaptive Opponent Power Scaling: prevents over-geared/full-squad runs from trivializing battles!
  const allyPower = computeArmyPower(allies);
  let enemyPower = computeArmyPower(enemies);
  const waveNum = Math.max(1, Number(waveDef.wave) || 1);
  const targetRatio = 0.80 + Math.min(0.45, (waveNum - 1) * 0.04);
  if (allyPower > 0 && enemyPower > 0 && enemyPower < allyPower * targetRatio) {
    const boost = Math.min(2.6, (allyPower * targetRatio) / enemyPower);
    const atkBoost = Math.pow(boost, 0.72);
    const defAdd = Math.min(24, Math.round((boost - 1) * 14));
    for (const e of enemies) {
      e.maxHp = Math.round(e.maxHp * boost);
      e.hp = e.maxHp;
      e.attack = Math.round(e.attack * atkBoost);
      e.armor += defAdd;
      e.resist += defAdd;
    }
    enemyPower = computeArmyPower(enemies);
  }

  // Deterministic interactive Terrain Power Tiles (stand on them during combat for live buffs!)
  const tileTypes = ['aether', 'bastion', 'haste'];
  const terrainTiles = [
    {
      id: 't1',
      type: tileTypes[Math.floor(rng.next() * tileTypes.length)],
      x: 1.5 + rng.next() * 1.1,
      y: rng.chance(0.5) ? 0.15 : 1.85,
      radius: 0.72,
    },
    {
      id: 't2',
      type: tileTypes[(Math.floor(rng.next() * tileTypes.length) + 1) % tileTypes.length],
      x: 2.3 + rng.next() * 1.1,
      y: 0.85 + rng.next() * 0.3,
      radius: 0.72,
    },
  ];
  if (terrainTiles[0].type === terrainTiles[1].type) {
    terrainTiles[1].type = tileTypes[(tileTypes.indexOf(terrainTiles[0].type) + 1) % tileTypes.length];
  }

  return {
    time: 0,
    maxTime: 135,
    order,
    focusEnemyUid: null,
    allyPower,
    enemyPower,
    allies,
    enemies,
    events: [],
    projectiles: [],
    terrainTiles,
    surge: hasSurge ? 50 : 25,
    surgeMult: hasSurge ? 1.3 : 1.0,
    activeSkills,
    surgeCooldown: 0,
    done: false,
    outcome: null,
    breached: false,
    biomeId: biome.id,
    burnMult: biome.burnMult * (activeSynergies.includes('Toxic Blaze') ? 1.35 : 1.0) * (1 + swBurn),
    swordColor: equippedSword?.color || null,
    healMult: (cores.includes('nature_core') ? 1.35 : 1.0) * (biome.id === 'ashen_sanctum' ? 1.1 : biome.id === 'sunken_sanctum' ? 1.2 : 1.0),
    activeSynergies,
    destinyMod,
    cores,
    burningTiles: [],
    tileTick: 0,
    biomeNote: biome.ambientBonus,
    nextSpawnId: eCounter,
    swapCooldown: 0,
    tagHistory: [],
  };
}

/** Builds a combat-ready allied hero object (used by live Tag-In / Deploy during combat). */
function buildTagAlly(u, relics = [], options = {}, x = 1, y = 1) {
  const { metaUnlocks = [], morale = 0, runLevel = 1, cores = [], order = 'balanced', destinyMod = null } = options;
  const eff = computeEffectiveStats(u, relics);
  const eq = u.equipmentId ? EQUIPMENT[u.equipmentId] : null;
  const evo = u.evolutionId ? EVOLUTIONS[u.evolutionId] : null;
  const moraleMult = 1 + Math.max(-0.12, Math.min(0.24, (morale || 0) * 0.01));
  const levelMult = 1 + Math.max(0, (runLevel || 1) - 1) * 0.04;
  let maxHp = eff.maxHp;
  let attack = eff.attack;
  let magicPower = eff.magicPower;
  let armor = eff.armor;
  let attackSpeed = eff.attackSpeed;
  let critChance = eff.critChance;
  let critDamage = eff.critDamage;
  let range = eff.range;
  if (cores.includes('pack_core') && u.baseId === 'warg') { attack = Math.round(attack * 1.22); attackSpeed *= 1.22; }
  if (cores.includes('blood_core')) { maxHp = Math.max(40, Math.round(maxHp * 0.88)); attack = Math.round(attack * 1.3); magicPower = Math.round(magicPower * 1.3); }
  if (eq?.effect === 'range_boost') range += 1;
  if (order === 'protect') armor = Math.round(armor * 1.18);
  if (metaUnlocks.includes('combat_might')) { attack = Math.round(attack * 1.15); magicPower = Math.round(magicPower * 1.15); }
  if (metaUnlocks.includes('combat_iron')) { maxHp = Math.round(maxHp * 1.15); armor += 10; }
  if (metaUnlocks.includes('combat_crit')) { critChance = Math.min(0.95, critChance + 0.10); critDamage += 0.25; }
  const hasSurgeTag = metaUnlocks.includes('combat_surge');
  attack = Math.round(attack * moraleMult * levelMult);
  magicPower = Math.round(magicPower * moraleMult * levelMult);
  maxHp = Math.round(maxHp * levelMult);
  if (destinyMod === 'overdrive') { attack = Math.round(attack * 1.35); magicPower = Math.round(magicPower * 1.35); maxHp = Math.max(40, Math.round(maxHp * 0.82)); }
  else if (destinyMod === 'horizon' && range > 1) { range += 2; critChance = Math.min(0.95, critChance + 0.15); }
  else if (destinyMod === 'crucible') { critDamage += 0.45; }
  return {
    uid: u.uid,
    team: 'ally',
    baseId: u.baseId,
    evolutionId: u.evolutionId,
    name: u.name,
    role: u.role,
    stars: u.stars,
    color: getUnitColor(u),
    x: Math.max(0, Math.min(COLS - 1, x)),
    y: Math.max(0, Math.min(ROWS - 1, y)),
    homeCol: u.col,
    homeRow: u.row,
    hp: Math.min(maxHp, Math.max(Math.round(maxHp * 0.45), u.currentHp || maxHp)),
    maxHp,
    shield: 25, // Brief protective tag-in barrier!
    attack,
    magicPower,
    armor,
    resist: eff.resist,
    attackSpeed,
    critChance,
    critDamage,
    dodge: eff.dodge,
    range,
    moveSpeed: eff.moveSpeed,
    energy: 35 + (hasSurgeTag ? 25 : 0) + (cores.includes('chrono_core') ? 30 : 0),
    energyMax: eff.energyMax,
    energyMult: hasSurgeTag ? 1.3 : 1.0,
    atkTimer: 0.15,
    ability: getUnitAbility(u),
    eqEffect: eq?.effect || null,
    trait: u.trait || null,
    element: u.element || null,
    customColors: u.customColors || null,
    customCrest: u.customCrest || null,
    passive: evo?.passive || (u.baseId === 'warg' ? 'lifesteal' : null),
    statuses: { burn: 0, burnTimer: 0, poisonStacks: 0, poisonTimer: 0, hasteTimer: 1.5, armorBuffTimer: 0, chillTimer: 0, silenceTimer: 0 },
    alive: true,
    damageDealt: 0,
    healingDone: 0,
    kills: 0,
    flashTimer: 0.28,
    moveTarget: null,
    holdPosTimer: 0,
    activeTileBuff: null,
  };
}

/** Live Tag-In Swap: replaces an active ally with a reserve hero at the exact same spot! */
export function swapCombatAlly(sim, outUid, inUnit, relics = [], options = {}) {
  if (!sim || sim.done || !inUnit) return { ok: false, reason: 'Combat not active.' };
  if ((sim.swapCooldown || 0) > 0) return { ok: false, reason: `Switch ready in ${sim.swapCooldown.toFixed(1)}s` };
  if (sim.allies.some((a) => a.uid === inUnit.uid && a.alive)) return { ok: false, reason: `${inUnit.name} is already fighting!` };
  let outIdx = sim.allies.findIndex((a) => a.uid === outUid && a.alive);
  if (outIdx < 0) outIdx = sim.allies.findIndex((a) => a.alive);
  let x = inUnit.col ?? 1, y = inUnit.row ?? 1;
  let outSnapshot = null;
  if (outIdx >= 0) {
    const out = sim.allies[outIdx];
    x = out.x;
    y = out.y;
    outSnapshot = { uid: out.uid, name: out.name, hp: out.hp, maxHp: out.maxHp, damageDealt: Math.round(out.damageDealt || 0), healingDone: Math.round(out.healingDone || 0) };
    if (!Array.isArray(sim.tagHistory)) sim.tagHistory = [];
    sim.tagHistory.push(outSnapshot);
    sim.allies.splice(outIdx, 1);
  }
  const existingDeadIdx = sim.allies.findIndex((a) => a.uid === inUnit.uid);
  if (existingDeadIdx >= 0) sim.allies.splice(existingDeadIdx, 1);
  const incoming = buildTagAlly(inUnit, relics, options, x, y);
  sim.allies.push(incoming);
  sim.swapCooldown = 1.8;
  sim.events.push({ type: 'tag_in', x: incoming.x, y: incoming.y, uid: incoming.uid, inName: incoming.name, outName: outSnapshot?.name || null });
  sim.events.push({ type: 'text', x: incoming.x, y: incoming.y, text: `TAG IN!`, color: '#4ade80' });
  return { ok: true, incoming, outSnapshot, mode: 'swap' };
}

/** Live Deploy: sends an extra reserve hero straight onto the battlefield without removing anyone! */
export function deployReserveAlly(sim, inUnit, relics = [], options = {}) {
  if (!sim || sim.done || !inUnit) return { ok: false, reason: 'Combat not active.' };
  if (sim.allies.some((a) => a.uid === inUnit.uid && a.alive)) return { ok: false, reason: `${inUnit.name} is already fighting!` };
  const existingIdx = sim.allies.findIndex((a) => a.uid === inUnit.uid);
  if (existingIdx >= 0) sim.allies.splice(existingIdx, 1);
  const tx = Math.max(0, Math.min(2, inUnit.col ?? 1));
  const ty = Math.max(0, Math.min(2, inUnit.row ?? 1));
  const incoming = buildTagAlly(inUnit, relics, options, tx, ty);
  sim.allies.push(incoming);
  sim.events.push({ type: 'tag_in', x: incoming.x, y: incoming.y, uid: incoming.uid, inName: incoming.name, outName: null });
  sim.events.push({ type: 'text', x: incoming.x, y: incoming.y, text: `+ ${incoming.name}!`, color: '#7dd3fc' });
  return { ok: true, incoming, mode: 'deploy' };
}

/** Command a single living allied hero to move freely anywhere on the 5x3 arena. */
export function commandUnitMove(sim, unitUid, tx, ty) {
  if (!sim || sim.done) return false;
  const u = sim.allies.find((a) => a.uid === unitUid && a.alive);
  if (!u) return false;
  u.moveTarget = {
    x: Math.max(0, Math.min(COLS - 1, tx)),
    y: Math.max(0, Math.min(ROWS - 1, ty)),
  };
  u.holdPosTimer = 1.8;
  sim.events.push({ type: 'move_cmd', x: u.moveTarget.x, y: u.moveTarget.y, uid: u.uid });
  return true;
}

/** Command all living allies to rally in a compact tactical formation around (tx, ty). */
export function commandSquadRally(sim, tx, ty) {
  if (!sim || sim.done) return 0;
  const living = sim.allies.filter((a) => a.alive);
  const offsets = [
    [0, 0], [0, -0.68], [0, 0.68], [-0.58, 0], [-0.58, -0.68], [-0.58, 0.68], [0.52, -0.35], [0.52, 0.35],
  ];
  living.forEach((u, i) => {
    const [ox, oy] = offsets[i % offsets.length];
    u.moveTarget = {
      x: Math.max(0, Math.min(COLS - 1, tx + ox)),
      y: Math.max(0, Math.min(ROWS - 1, ty + oy)),
    };
    u.holdPosTimer = 4.2;
  });
  sim.events.push({ type: 'rally', x: Math.max(0, Math.min(COLS - 1, tx)), y: Math.max(0, Math.min(ROWS - 1, ty)) });
  return living.length;
}

/** Trigger the manual Team Forge Surge ultimate when sim.surge >= 100. */
export function triggerForgeSurge(sim, rng = null) {
  if (!sim || sim.done || (sim.surge || 0) < 100) return { ok: false, reason: 'Forge Surge not charged yet.' };
  sim.surge = 0;
  sim.surgeCooldown = 0.6;
  const livingAllies = sim.allies.filter((a) => a.alive);
  const avgAtk = livingAllies.length
    ? livingAllies.reduce((s, a) => s + Math.max(a.attack, a.magicPower || 0), 0) / livingAllies.length
    : 40;
  for (const a of livingAllies) {
    applyHeal(sim, a, a, Math.round(a.maxHp * 0.22));
    a.shield += 65;
    a.statuses.hasteTimer = Math.max(a.statuses.hasteTimer, 3.0);
  }
  for (const e of sim.enemies) {
    if (!e.alive) continue;
    applyDamage(sim, null, e, Math.round(avgAtk * 1.15), { isMagic: true, label: 'CRIT' }, rng);
    e.statuses.chillTimer = Math.max(e.statuses.chillTimer, 2.8);
    e.atkTimer = Math.max(e.atkTimer, 0.75);
  }
  sim.events.push({ type: 'surge', x: 2, y: 1 });
  return { ok: true };
}

function chooseTarget(sim, actor, foes) {
  const living = foes.filter((f) => f.alive);
  if (!living.length) return null;

  if (actor.team === 'ally' && sim.order === 'focus' && sim.focusEnemyUid) {
    const focused = living.find((f) => f.uid === sim.focusEnemyUid);
    if (focused) return focused;
  }

  // Cinder Bolt archer & Shade Blade assassin prefer fragile backline allies
  if (actor.team === 'enemy' && (actor.archetype === 'Archer' || actor.archetype === 'Assassin')) {
    const back = [...living].sort((a, b) => a.x - b.x || a.hp - b.hp);
    return back[0];
  }

  // Default: closest target
  living.sort((a, b) => dist(actor, a) - dist(actor, b));
  return living[0];
}

function applyDamage(sim, attacker, target, rawDmg, opts = {}, rng) {
  if (!target.alive) return 0;
  const { isMagic = false, ignoreArmor = false, label = '' } = opts;

  if (!ignoreArmor && target.dodge && rng && rng.chance(target.dodge)) {
    sim.events.push({ type: 'text', x: target.x, y: target.y, text: 'DODGE', color: '#cbd5e1' });
    return 0;
  }

  const def = ignoreArmor ? 0 : isMagic ? target.resist : target.armor + (target.statuses.armorBuffTimer > 0 ? 15 : 0);
  let dmg = ignoreArmor ? Math.max(1, Math.round(rawDmg)) : calcMitigatedDamage(rawDmg, def, isMagic);

  if (target.eqEffect === 'damage_reduce') {
    dmg = Math.max(1, Math.round(dmg * 0.9));
  }

  let absorbed = 0;
  if (target.shield > 0) {
    absorbed = Math.min(target.shield, dmg);
    target.shield -= absorbed;
    dmg -= absorbed;
  }

  target.hp -= dmg;
  target.flashTimer = 0.14;
  if (attacker) attacker.damageDealt = (attacker.damageDealt || 0) + dmg + absorbed;

  // Thorn Bastion reflect
  if (target.passive === 'reflect' && attacker && attacker.alive && !ignoreArmor) {
    const refDmg = Math.max(3, Math.round(rawDmg * 0.18));
    attacker.hp -= refDmg;
    target.damageDealt = (target.damageDealt || 0) + refDmg;
    if (attacker.hp <= 0) {
      attacker.hp = 0;
      attacker.alive = false;
    }
  }

  sim.events.push({
    type: 'dmg',
    x: target.x,
    y: target.y,
    amount: dmg + absorbed,
    shielded: absorbed > 0,
    color: label === 'CRIT' ? '#fde047' : isMagic ? '#c084fc' : ignoreArmor ? '#a855f7' : target.team === 'enemy' ? '#f8fafc' : '#fb7185',
    crit: label === 'CRIT',
  });

  if (target.hp <= 0) {
    target.hp = 0;
    target.alive = false;
    if (attacker && attacker.team === 'ally') {
      sim.surge = Math.min(100, (sim.surge || 0) + 14);
      attacker.kills = (attacker.kills || 0) + 1;
    }
    if (attacker && attacker.trait === 'bloodthirsty') {
      attacker.attack = Math.round(attacker.attack * 1.1);
    }
    sim.events.push({ type: 'death', x: target.x, y: target.y, team: target.team, color: target.color });
  }
  return dmg + absorbed;
}

function applyHeal(sim, healer, target, amount) {
  if (!target.alive || sim.destinyMod === 'crucible') return;
  const before = target.hp;
  const scaled = amount * (healer?.team === 'ally' ? (sim.healMult || 1) : 1);
  target.hp = Math.min(target.maxHp, target.hp + Math.round(scaled));
  const actual = target.hp - before;
  if (actual > 0) {
    if (healer) healer.healingDone = (healer.healingDone || 0) + actual;
    sim.events.push({ type: 'heal', x: target.x, y: target.y, amount: actual, color: '#4ade80' });
  }
}

function triggerAbility(sim, actor, target, allies, foes, rng) {
  const livingFoes = foes.filter((f) => f.alive);
  const livingAllies = allies.filter((a) => a.alive);
  const ab = actor.ability?.id;
  const orderAtkMult = actor.team === 'ally' && sim.order === 'aggressive' ? 1.18 : 1.0;
  const baseAtk = actor.attack * orderAtkMult * (actor.eqEffect === 'low_hp_fury' && actor.hp < actor.maxHp * 0.5 ? 1.35 : 1.0);
  const baseMag = Math.max(20, actor.magicPower || baseAtk) * orderAtkMult;

  sim.events.push({ type: 'ability', x: actor.x, y: actor.y, name: actor.ability?.name || 'Skill', color: actor.color });

  switch (ab) {
    case 'cleaving_strike': {
      applyDamage(sim, actor, target, baseAtk * 1.65, {}, rng);
      const adj = livingFoes.find((f) => f.uid !== target.uid && dist(f, target) <= 1.6);
      if (adj) applyDamage(sim, actor, adj, baseAtk * 0.55, {}, rng);
      break;
    }
    case 'sanctum_ward': {
      const lowest = [...livingAllies].sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0];
      if (lowest) applyHeal(sim, actor, lowest, 55);
      actor.shield += 65;
      applyDamage(sim, actor, target, baseAtk * 1.5, {}, rng);
      break;
    }
    case 'rift_frenzy': {
      applyDamage(sim, actor, target, baseAtk * 2.1, { label: 'CRIT' }, rng);
      target.statuses.burn = Math.max(target.statuses.burn, 10);
      target.statuses.burnTimer = 4.0;
      break;
    }
    case 'aegis_guard': {
      actor.shield += Math.round(actor.maxHp * 0.3);
      actor.statuses.armorBuffTimer = 4.0;
      break;
    }
    case 'bastion_dome': {
      const sh = Math.round(actor.maxHp * 0.26);
      for (const a of livingAllies) {
        if (dist(a, actor) <= 1.6) a.shield += sh;
      }
      break;
    }
    case 'shrapnel_slam': {
      applyDamage(sim, actor, target, baseAtk * 1.6, {}, rng);
      target.statuses.poisonStacks = Math.min(8, target.statuses.poisonStacks + 2);
      target.statuses.poisonTimer = 4.5;
      const adj = livingFoes.find((f) => f.uid !== target.uid && dist(f, target) <= 1.6);
      if (adj) {
        applyDamage(sim, actor, adj, baseAtk * 0.8, {}, rng);
        adj.statuses.poisonStacks = Math.min(8, adj.statuses.poisonStacks + 1);
        adj.statuses.poisonTimer = 4.5;
      }
      break;
    }
    case 'twin_volley': {
      const targets = [target, ...livingFoes.filter((f) => f.uid !== target.uid)].slice(0, 2);
      for (const t of targets) {
        sim.projectiles.push({ fromX: actor.x, fromY: actor.y, toX: t.x, toY: t.y, color: actor.color, life: 0.22 });
        applyDamage(sim, actor, t, baseAtk * 1.15, {}, rng);
      }
      break;
    }
    case 'gale_barrage': {
      const pool = [...livingFoes];
      for (let i = 0; i < 3 && pool.length > 0; i++) {
        const t = pool[i % pool.length];
        if (!t.alive) continue;
        sim.projectiles.push({ fromX: actor.x, fromY: actor.y, toX: t.x, toY: t.y, color: '#22c55e', life: 0.24 });
        applyDamage(sim, actor, t, baseAtk * 1.2, {}, rng);
      }
      break;
    }
    case 'toxic_fang': {
      const low = [...livingFoes].sort((a, b) => a.hp - b.hp)[0] || target;
      sim.projectiles.push({ fromX: actor.x, fromY: actor.y, toX: low.x, toY: low.y, color: '#a855f7', life: 0.24 });
      applyDamage(sim, actor, low, baseAtk * 1.5, {}, rng);
      low.statuses.poisonStacks = Math.min(10, low.statuses.poisonStacks + 3);
      low.statuses.poisonTimer = 5.0;
      break;
    }
    case 'aether_mend': {
      const low = [...livingAllies].sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0];
      if (low) applyHeal(sim, actor, low, 58);
      sim.projectiles.push({ fromX: actor.x, fromY: actor.y, toX: target.x, toY: target.y, color: '#c084fc', life: 0.24 });
      applyDamage(sim, actor, target, baseMag * 1.45, { isMagic: true }, rng);
      break;
    }
    case 'solar_bloom': {
      for (const a of livingAllies) {
        applyHeal(sim, actor, a, 58);
        a.statuses.hasteTimer = 4.0;
      }
      break;
    }
    case 'cinder_nova': {
      const splash = [target, ...livingFoes.filter((f) => f.uid !== target.uid && dist(f, target) <= 1.9)].slice(0, 3);
      for (const t of splash) {
        applyDamage(sim, actor, t, baseMag * 1.55, { isMagic: true }, rng);
        t.statuses.burn = Math.max(t.statuses.burn, 11);
        t.statuses.burnTimer = 4.0;
      }
      break;
    }
    case 'savage_bite': {
      const dealt = applyDamage(sim, actor, target, baseAtk * 1.6, {}, rng);
      applyHeal(sim, actor, actor, Math.max(12, dealt * 0.28));
      target.statuses.burn = Math.max(target.statuses.burn, 7);
      target.statuses.burnTimer = 3.0;
      break;
    }
    case 'rend_leap': {
      const low = [...livingFoes].sort((a, b) => a.hp - b.hp)[0] || target;
      const dealt = applyDamage(sim, actor, low, baseAtk * 2.1, { label: 'CRIT' }, rng);
      low.statuses.poisonStacks = Math.min(10, low.statuses.poisonStacks + 2);
      low.statuses.poisonTimer = 4.5;
      applyHeal(sim, actor, actor, Math.max(16, dealt * 0.25));
      break;
    }
    case 'pack_howl': {
      for (const a of livingAllies) a.statuses.hasteTimer = 4.0;
      applyDamage(sim, actor, target, baseAtk * 1.65, {}, rng);
      break;
    }
    case 'soul_conduit': {
      for (const a of livingAllies) a.energy = Math.min(a.energyMax, a.energy + 35);
      const low = [...livingAllies].sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0];
      if (low) low.shield += 50;
      break;
    }
    case 'astral_surge': {
      for (const a of livingAllies) {
        a.energy = Math.min(a.energyMax, a.energy + 45);
        a.shield += 55;
      }
      break;
    }
    case 'soul_lance': {
      sim.projectiles.push({ fromX: actor.x, fromY: actor.y, toX: target.x, toY: target.y, color: '#818cf8', life: 0.24 });
      applyDamage(sim, actor, target, baseMag * 1.85, { ignoreArmor: true }, rng);
      target.statuses.poisonStacks = Math.min(10, target.statuses.poisonStacks + 2);
      target.statuses.poisonTimer = 4.5;
      break;
    }
    default:
      applyDamage(sim, actor, target, baseAtk * 1.4, {}, rng);
  }
}

function tickStatuses(sim, unit, dt) {
  if (!unit.alive) return;
  if (unit.flashTimer > 0) unit.flashTimer = Math.max(0, unit.flashTimer - dt);
  if (unit.swingTimer > 0) unit.swingTimer = Math.max(0, unit.swingTimer - dt);
  if (unit.parryTimer > 0) unit.parryTimer = Math.max(0, unit.parryTimer - dt);
  if (unit.statuses.hasteTimer > 0) unit.statuses.hasteTimer = Math.max(0, unit.statuses.hasteTimer - dt);
  if (unit.statuses.armorBuffTimer > 0) unit.statuses.armorBuffTimer = Math.max(0, unit.statuses.armorBuffTimer - dt);
  if (unit.statuses.chillTimer > 0) unit.statuses.chillTimer = Math.max(0, unit.statuses.chillTimer - dt);
  if (unit.statuses.silenceTimer > 0) unit.statuses.silenceTimer = Math.max(0, unit.statuses.silenceTimer - dt);

  if (unit.statuses.burnTimer > 0) {
    const prevSec = Math.floor(unit.statuses.burnTimer);
    unit.statuses.burnTimer = Math.max(0, unit.statuses.burnTimer - dt);
    if (Math.floor(unit.statuses.burnTimer) < prevSec) {
      applyDamage(sim, null, unit, unit.statuses.burn * (sim.burnMult || 1), { isMagic: true });
    }
  }

  if (unit.statuses.poisonTimer > 0 && unit.statuses.poisonStacks > 0) {
    const prevSec = Math.floor(unit.statuses.poisonTimer);
    unit.statuses.poisonTimer = Math.max(0, unit.statuses.poisonTimer - dt);
    if (Math.floor(unit.statuses.poisonTimer) < prevSec) {
      applyDamage(sim, null, unit, unit.statuses.poisonStacks * 5, { ignoreArmor: true });
    }
    if (unit.statuses.poisonTimer === 0) unit.statuses.poisonStacks = 0;
  }
}

function updateBoss(sim, boss, dt, rng) {
  if (!boss.alive || !boss.isBoss) return;
  const bDef = BOSSES[boss.enemyId] || BOSSES.gatebreaker;
  const isReelEater = boss.enemyId === 'reel_eater';
  const isAsh = boss.enemyId === 'ash_colossus';
  const isMirror = boss.enemyId === 'mirror_queen';
  const isTime = boss.enemyId === 'time_warden';

  // Phase 2 transition (< 50% HP)
  if (!boss.summonedPhase2 && boss.hp / boss.maxHp <= bDef.phase2Threshold) {
    boss.bossPhase = 2;
    boss.summonedPhase2 = true;
    boss.shield += isReelEater || isTime ? 260 : 190;
    boss.attack = Math.round(boss.attack * 1.18);
    sim.events.push({ type: 'banner', text: `PHASE 2: ${bDef.name.toUpperCase()} ENRAGED!` });
    if (isReelEater) sim.events.push({ type: 'corrupt_reel' });

    const summonId = isReelEater ? 'cinder_bolt' : isMirror ? 'shade_blade' : 'ash_crawler';
    for (const r of [0, 2]) {
      const cDef = ENEMIES[summonId];
      const strongAlly = isMirror && sim.allies.length ? [...sim.allies].sort((a, b) => b.maxHp - a.maxHp)[0] : null;
      sim.enemies.push({
        uid: `e_${sim.nextSpawnId++}`,
        team: 'enemy',
        enemyId: summonId,
        name: strongAlly ? `Mirror ${strongAlly.name.split(' ')[0]}` : cDef.name,
        archetype: cDef.archetype,
        color: cDef.color,
        isBoss: false,
        x: Math.min(4, boss.x + 0.3),
        y: r,
        hp: Math.round((strongAlly ? strongAlly.maxHp * 0.45 : cDef.stats.maxHp) * (isReelEater ? 1.8 : 1.1)),
        maxHp: Math.round((strongAlly ? strongAlly.maxHp * 0.45 : cDef.stats.maxHp) * (isReelEater ? 1.8 : 1.1)),
        shield: 0,
        attack: Math.round((strongAlly ? strongAlly.attack * 0.65 : cDef.stats.attack) * (isReelEater ? 1.5 : 1.05)),
        magicPower: 0,
        armor: cDef.stats.armor,
        resist: cDef.stats.resist,
        attackSpeed: cDef.stats.attackSpeed,
        critChance: cDef.stats.critChance,
        critDamage: cDef.stats.critDamage,
        dodge: 0,
        range: cDef.stats.range,
        moveSpeed: cDef.stats.moveSpeed,
        atkTimer: 0.4,
        statuses: { burn: 0, burnTimer: 0, poisonStacks: 0, poisonTimer: 0, hasteTimer: 0, armorBuffTimer: 0, chillTimer: 0, silenceTimer: 0 },
        alive: true,
        flashTimer: 0,
      });
    }
  }

  // Telegraphed Slam / Rift Beam / Temporal Pulse
  if (boss.telegraphActive) {
    boss.telegraphTimer -= dt;
    if (boss.telegraphTimer <= 0) {
      boss.telegraphActive = false;
      boss.slamTimer = boss.bossPhase === 2 ? 4.2 : bDef.slamCooldown;
      sim.events.push({ type: 'shockwave', x: Math.max(0.5, boss.x - 1), y: boss.y, rows: boss.telegraphRows });
      if (isReelEater) sim.events.push({ type: 'corrupt_reel' });
      for (const a of sim.allies) {
        if (!a.alive) continue;
        const inRange = isReelEater || isTime || isMirror || a.x >= boss.x - 2.4;
        if (boss.telegraphRows.includes(Math.round(a.y)) && inRange) {
          applyDamage(sim, boss, a, boss.attack * (boss.bossPhase === 2 ? 1.55 : 1.32), { isMagic: isReelEater || isMirror || isTime }, rng);
          if (isAsh) { a.statuses.burn = Math.max(a.statuses.burn, 12); a.statuses.burnTimer = 4.0; }
          if (isTime) { a.statuses.chillTimer = 3.5; a.statuses.silenceTimer = 2.8; }
          if (!isReelEater && !isTime) a.x = Math.max(0, a.x - 0.8);
        }
      }
      if (isAsh) {
        for (const r of boss.telegraphRows) sim.burningTiles.push({ row: r, timer: 5.5 });
      }
    }
  } else {
    boss.slamTimer -= dt;
    if (boss.slamTimer <= 0) {
      boss.telegraphActive = true;
      boss.telegraphTimer = bDef.telegraphDuration;
      const bRow = Math.round(boss.y);
      boss.telegraphRows = boss.bossPhase === 2 ? [0, 1, 2] : [...new Set([bRow, Math.min(2, bRow + 1)])];
      sim.events.push({ type: 'telegraph', rows: boss.telegraphRows, duration: bDef.telegraphDuration });
    }
  }
}

export function stepCombat(sim, rng, dt = DT) {
  if (sim.done) return sim;
  sim.time += dt;
  sim.surge = Math.min(100, (sim.surge || 0) + 5.5 * (sim.surgeMult || 1) * dt);
  if (sim.surgeCooldown > 0) sim.surgeCooldown = Math.max(0, sim.surgeCooldown - dt);
  if (sim.swapCooldown > 0) sim.swapCooldown = Math.max(0, sim.swapCooldown - dt);

  // Update interactive Terrain Power Tile buffs for allied heroes
  const tiles = sim.terrainTiles || [];
  for (const a of sim.allies) {
    if (!a.alive) continue;
    if (a.holdPosTimer > 0) a.holdPosTimer = Math.max(0, a.holdPosTimer - dt);
    const prevBuff = a.activeTileBuff;
    const hitTile = tiles.find((t) => Math.hypot(a.x - t.x, a.y - t.y) <= t.radius);
    a.activeTileBuff = hitTile ? hitTile.type : null;
    if (a.activeTileBuff && !prevBuff) {
      sim.surge = Math.min(100, (sim.surge || 0) + 10);
      sim.events.push({ type: 'text', x: a.x, y: a.y, text: a.activeTileBuff === 'aether' ? '+ATK RUNE' : a.activeTileBuff === 'bastion' ? '+DEF RUNE' : '+SPD RUNE', color: '#7dd3fc' });
    }
    if (a.activeTileBuff === 'aether') a.energy = Math.min(a.energyMax, a.energy + 12 * dt);
    if (a.activeTileBuff === 'bastion') a.shield = Math.min(Math.round(a.maxHp * 0.45), a.shield + 9 * dt);
  }

  // Update & tick burning ground tiles (Ash Colossus / Redrock Canyon)
  sim.burningTiles = (sim.burningTiles || []).filter((bt) => { bt.timer -= dt; return bt.timer > 0; });
  sim.tileTick = (sim.tileTick || 0) + dt;
  if (sim.tileTick >= 1.0) {
    sim.tileTick = 0;
    const burnRows = new Set(sim.burningTiles.map((bt) => bt.row));
    if (burnRows.size > 0) {
      for (const a of sim.allies) {
        if (a.alive && burnRows.has(Math.round(a.y))) applyDamage(sim, null, a, 12 * (sim.burnMult || 1), { isMagic: true }, rng);
      }
    }
  }

  // Decay visual projectiles
  sim.projectiles = sim.projectiles
    .map((p) => ({ ...p, life: p.life - dt }))
    .filter((p) => p.life > 0);

  const all = [...sim.allies, ...sim.enemies];
  for (const u of all) tickStatuses(sim, u, dt);

  for (const e of sim.enemies) {
    if (e.isBoss && e.alive) updateBoss(sim, e, dt, rng);
  }

  for (const actor of all) {
    if (!actor.alive) continue;
    const allies = actor.team === 'ally' ? sim.allies : sim.enemies;
    const foes = actor.team === 'ally' ? sim.enemies : sim.allies;
    const target = chooseTarget(sim, actor, foes);
    if (!target) continue;

    const d = dist(actor, target);
    const attackRange = actor.range === 1 ? 0.78 : actor.range + 0.45;

    // Enemy Healer & Summoner archetype actions
    if (actor.team === 'enemy' && (actor.archetype === 'Healer' || actor.archetype === 'Summoner')) {
      actor.enemySkillTimer -= dt;
      if (actor.enemySkillTimer <= 0) {
        if (actor.archetype === 'Healer') {
          actor.enemySkillTimer = 3.2;
          const injured = [...sim.enemies].filter((e) => e.alive).sort((a, b) => a.hp / a.maxHp - b.hp / b.maxHp)[0];
          if (injured) applyHeal(sim, actor, injured, injured.maxHp * 0.16);
        } else if (actor.archetype === 'Summoner' && sim.enemies.filter((e) => e.alive).length < 10) {
          actor.enemySkillTimer = 5.8;
          const cDef = ENEMIES.ash_crawler;
          sim.enemies.push({
            uid: `e_${sim.nextSpawnId++}`, team: 'enemy', enemyId: 'ash_crawler', name: cDef.name,
            archetype: cDef.archetype, color: cDef.color, isBoss: false, x: Math.max(2, actor.x - 0.4), y: actor.y,
            hp: cDef.stats.maxHp, maxHp: cDef.stats.maxHp, shield: 0, attack: cDef.stats.attack, magicPower: 0,
            armor: cDef.stats.armor, resist: cDef.stats.resist, attackSpeed: cDef.stats.attackSpeed, critChance: cDef.stats.critChance,
            critDamage: cDef.stats.critDamage, dodge: 0, range: 1, moveSpeed: cDef.stats.moveSpeed, atkTimer: 0.4,
            statuses: { burn: 0, burnTimer: 0, poisonStacks: 0, poisonTimer: 0, hasteTimer: 0, armorBuffTimer: 0, chillTimer: 0, silenceTimer: 0 },
            alive: true, flashTimer: 0,
          });
        }
      }
    }

    // Manual tactical movement command (player can move any hero anywhere during fight!)
    if (actor.team === 'ally' && actor.moveTarget) {
      const dx = actor.moveTarget.x - actor.x;
      const dy = actor.moveTarget.y - actor.y;
      const md = Math.hypot(dx, dy);
      if (md <= 0.12) {
        actor.x = actor.moveTarget.x;
        actor.y = actor.moveTarget.y;
        actor.moveTarget = null;
        // Hold briefly only if an enemy is already close; otherwise resume fighting cleanly!
        actor.holdPosTimer = d <= attackRange + 0.75 ? 2.2 : 0;
      } else {
        const sprint = actor.activeTileBuff === 'haste' ? 2.1 : 1.75;
        const step = Math.min(md, actor.moveSpeed * sprint * dt);
        actor.x = Math.max(0, Math.min(COLS - 1, actor.x + (dx / md) * step));
        actor.y = Math.max(0, Math.min(ROWS - 1, actor.y + (dy / md) * step));
        // Allow firing ranged attacks while sprinting if enemy is in range!
        if (d > attackRange || actor.range <= 1) continue;
      }
    }

    // Check Retreat order & Cowardly trait
    if (actor.team === 'ally' && sim.order === 'retreat' && actor.hp < actor.maxHp * 0.45 && actor.x > 0.15) {
      actor.x = Math.max(0, actor.x - actor.moveSpeed * dt * 1.25);
      continue;
    }

    // Movement (allies in 'hold', 'protect', or holding a manual position stay planted!)
    if (d > attackRange) {
      const canMove = !(actor.team === 'ally' && (sim.order === 'hold' || sim.order === 'protect' || actor.holdPosTimer > 0));
      if (canMove && !(actor.isBoss && actor.telegraphActive)) {
        const dx = target.x - actor.x;
        const dy = target.y - actor.y;
        const len = Math.hypot(dx, dy) || 1;
        const cowardBoost = actor.trait === 'cowardly' && actor.hp < actor.maxHp * 0.5 ? 1.3 : 1.0;
        const tileSpd = actor.activeTileBuff === 'haste' ? 1.3 : 1.0;
        actor.x = Math.max(0, Math.min(COLS - 1, actor.x + (dx / len) * actor.moveSpeed * cowardBoost * tileSpd * dt));
        actor.y = Math.max(0, Math.min(ROWS - 1, actor.y + (dy / len) * actor.moveSpeed * cowardBoost * tileSpd * dt));
      }
      continue;
    }

    const hasteMult = (actor.statuses.hasteTimer > 0 ? 1.18 : 1.0) * (actor.activeTileBuff === 'haste' ? 1.28 : 1.0);
    const chillMult = actor.statuses.chillTimer > 0 ? 0.82 : 1.0;
    const speedOrderMult = actor.team === 'ally' && sim.order === 'aggressive' ? 1.1 : 1.0;
    actor.atkTimer -= dt * actor.attackSpeed * hasteMult * chillMult * speedOrderMult;

    if (actor.atkTimer <= 0 && !(actor.isBoss && actor.telegraphActive)) {
      actor.atkTimer = 1.0;

      // Energy ability trigger for player units (disabled while Time Warden silenced!)
      if (actor.team === 'ally' && actor.ability && actor.energy >= actor.energyMax && !(actor.statuses.silenceTimer > 0)) {
        actor.energy = 0;
        triggerAbility(sim, actor, target, allies, foes, rng);
      } else {
        const isMagic = actor.team === 'ally' && actor.role === 'mage';
        const orderDmgMult = actor.team === 'ally' && sim.order === 'aggressive' ? 1.18 : actor.team === 'ally' && sim.order === 'hold' ? 0.96 : 1.0;
        const furyMult = actor.eqEffect === 'low_hp_fury' && actor.hp < actor.maxHp * 0.5 ? 1.35 : 1.0;
        const unstableMult = actor.trait === 'unstable' ? (0.8 + rng.next() * 0.4) : 1.0;
        const tileAtkMult = actor.activeTileBuff === 'aether' ? 1.25 : 1.0;
        // Tactical Flanking bonus: attacking from behind OR side-lane flank!
        const isFlank = actor.team === 'ally' && (actor.x > target.x + 0.2 || (Math.abs(actor.y - target.y) >= 0.72 && sim.allies.some((o) => o.alive && o.uid !== actor.uid && Math.abs(o.y - target.y) < 0.5 && o.x < target.x)));
        const flankMult = isFlank ? 1.25 : 1.0;
        const mimicBase = actor.archetype === 'Mimic' ? Math.max(actor.attack, target.attack * 0.8) : actor.attack;
        let raw = (isMagic ? Math.max(mimicBase, actor.magicPower) : mimicBase) * orderDmgMult * furyMult * unstableMult * tileAtkMult * flankMult;
        let isCrit = false;
        if (rng.chance(actor.critChance)) {
          raw *= actor.critDamage;
          isCrit = true;
        }
        if (actor.range > 1) {
          const kind = (actor.team === 'ally' && actor.role === 'mage') ? 'magic'
            : (actor.team === 'ally' && actor.baseId === 'wisp') ? 'aether'
              : (actor.team === 'enemy' && (actor.archetype === 'Disruptor' || actor.archetype === 'Summoner' || actor.archetype === 'Healer')) ? 'hex'
                : 'arrow';
          sim.projectiles.push({ fromX: actor.x, fromY: actor.y, toX: target.x, toY: target.y, fromBoss: !!actor.isBoss, toBoss: !!target.isBoss, color: actor.color, kind, life: 0.28, maxLife: 0.28 });
          if (kind === 'arrow') sim.events.push({ type: 'arrow', x: actor.x, y: actor.y });
          else if (actor.element === 'fire') sim.events.push({ type: 'fire', x: actor.x, y: actor.y });
        } else {
          actor.swingTimer = 0.30;
          actor.swingDir = actor.team === 'ally' ? 1 : -1;
          const isDuel = (target.range || 1) <= 1.6;
          if (isDuel) {
            target.swingTimer = Math.max(target.swingTimer || 0, 0.28);
            target.parryTimer = 0.30;
            sim.events.push({ type: 'clash', x: (actor.x + target.x) * 0.5, y: (actor.y + target.y) * 0.5, dir: actor.swingDir, color: actor.team === 'ally' ? (sim.swordColor || '#f6cf5e') : '#fb7185' });
          } else {
            sim.events.push({ type: 'slash', x: (actor.x + target.x) * 0.5, y: target.y, dir: actor.swingDir, color: actor.team === 'ally' ? (sim.swordColor || '#f6cf5e') : '#fb7185' });
          }
        }
        const dealt = applyDamage(sim, actor, target, raw, { isMagic: isMagic || actor.archetype === 'Disruptor', label: isCrit ? 'CRIT' : '' }, rng);
        if (isFlank && actor.team === 'ally') {
          sim.events.push({ type: 'text', x: target.x, y: target.y - 0.3, text: 'FLANK!', color: '#38bdf8' });
        }
        if (actor.team === 'ally') {
          sim.surge = Math.min(100, (sim.surge || 0) + (isCrit ? 8 : 4));
        }

        if (actor.archetype === 'Disruptor' && target.alive) {
          target.energy = Math.max(0, target.energy - 18);
          target.statuses.chillTimer = 2.0;
        }
        if (isCrit && actor.team === 'ally' && (sim.cores || []).includes('spark_core')) {
          const splash = foes.find((f) => f.alive && f.uid !== target.uid && dist(f, target) <= 1.9);
          if (splash) applyDamage(sim, actor, splash, raw * 0.35, { isMagic: true }, rng);
        }

        if (actor.passive === 'lifesteal' || actor.eqEffect === 'lifesteal') {
          applyHeal(sim, actor, actor, Math.max(3, Math.round(dealt * 0.2)));
        }
        if (actor.eqEffect === 'burn' || actor.element === 'fire') {
          target.statuses.burn = Math.max(target.statuses.burn, 8);
          target.statuses.burnTimer = 3.0;
        }
        if (actor.element === 'frost') {
          target.statuses.chillTimer = 3.0;
        }
        if (actor.passive === 'poison_arrows' || actor.element === 'venom') {
          target.statuses.poisonStacks = Math.min(10, target.statuses.poisonStacks + 1);
          target.statuses.poisonTimer = 4.5;
        }

        if (actor.team === 'ally') {
          actor.energy = Math.min(actor.energyMax, actor.energy + Math.round((actor.eqEffect === 'haste_energy' ? 34 : 26) * (actor.energyMult || 1)));
        }
      }
    }
  }

  // Check end conditions
  const aliveAllies = sim.allies.filter((a) => a.alive).length;
  const aliveEnemies = sim.enemies.filter((e) => e.alive).length;

  if (aliveEnemies === 0) {
    sim.done = true;
    sim.outcome = 'win';
  } else if (aliveAllies === 0 || sim.time >= sim.maxTime) {
    sim.done = true;
    sim.outcome = 'lose';
  }

  return sim;
}

export function runCombatToEnd(sim, rng, maxTicks = 1200) {
  let ticks = 0;
  while (!sim.done && ticks < maxTicks) {
    stepCombat(sim, rng, DT);
    ticks++;
  }
  return sim;
}

/**
 * In-fight Health Bandage revive & emergency mend!
 * - If any ally has fallen (!alive), revives the chosen (or first) fallen ally at 60% Max HP!
 * - Otherwise heals the most-injured living ally for +45% Max HP!
 */
export function useBandage(sim, targetUid = null) {
  if (!sim || sim.done) return { ok: false, reason: 'Combat not active.' };
  const fallen = sim.allies.filter((a) => !a.alive);
  if (fallen.length) {
    const hero = (targetUid && fallen.find((a) => a.uid === targetUid)) || fallen[0];
    const healHp = Math.max(40, Math.round(hero.maxHp * 0.60));
    hero.alive = true;
    hero.hp = healHp;
    hero.shield = Math.max(hero.shield || 0, Math.round(hero.maxHp * 0.12));
    hero.flashTimer = 0.45;
    hero.statuses = { burn: 0, burnTimer: 0, poisonStacks: 0, poisonTimer: 0, hasteTimer: 2.5, armorBuffTimer: 2.5, chillTimer: 0, silenceTimer: 0 };
    sim.events.push({ type: 'revive', x: hero.x, y: hero.y, amount: healHp, name: hero.name, color: '#4ade80' });
    sim.events.push({ type: 'text', x: hero.x, y: hero.y - 0.35, text: 'REVIVED!', color: '#4ade80' });
    return { ok: true, mode: 'revive', hero, amount: healHp };
  }
  const alive = sim.allies.filter((a) => a.alive);
  if (!alive.length) return { ok: false, reason: 'No allies available.' };
  const target = (targetUid && alive.find((a) => a.uid === targetUid))
    || alive.slice().sort((a, b) => (a.hp / Math.max(1, a.maxHp)) - (b.hp / Math.max(1, b.maxHp)))[0];
  if (target.hp >= target.maxHp) return { ok: false, reason: 'Squad already at full HP!' };
  const healAmt = Math.max(25, Math.round(target.maxHp * 0.45));
  const before = target.hp;
  target.hp = Math.min(target.maxHp, target.hp + healAmt);
  const gained = target.hp - before;
  target.healingDone = (target.healingDone || 0) + gained;
  target.flashTimer = 0.25;
  sim.events.push({ type: 'heal', x: target.x, y: target.y, amount: gained, color: '#4ade80' });
  sim.events.push({ type: 'text', x: target.x, y: target.y - 0.3, text: `+${gained} HP`, color: '#4ade80' });
  return { ok: true, mode: 'heal', hero: target, amount: gained };
}
