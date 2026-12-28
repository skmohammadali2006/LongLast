/**
 * FATEFORGE — Headless Monte Carlo Balance Simulation (300 runs).
 * Run: node tests/balance_sim.mjs
 */
import { RngService } from '../js/core/rng.js';
import { createSlotState, spinMachine, toggleLock } from '../js/core/slot_engine.js';
import { createUnit, applyAbsorb, evolveUnit, computeEffectiveStats } from '../js/core/units.js';
import { createEconomy, addShards, spendGold } from '../js/core/economy.js';
import { generateRewardChoices } from '../js/core/rewards.js';
import { createCombatSim, runCombatToEnd } from '../js/core/combat.js';
import { WAVES, UNITS, COMMANDER, SYMBOLS } from '../js/data/content.js';

const RUNS = 300;
const waveClears = Array(WAVES.length).fill(0);
let totalSpins = 0;
let totalMatches = 0;
let victories = 0;
const evoPicks = {};

for (let i = 0; i < RUNS; i++) {
  const rng = new RngService(`SIM-${i}`);
  const slotRng = rng.stream('slot');
  const eco = createEconomy();
  const slot = createSlotState();
  const units = [createUnit('vanguard', 1, 2)];
  const cores = [];
  const relics = [];
  const invEq = [];
  let lives = COMMANDER.startingLives;
  let alive = true;

  const summon = (unitId) => {
    if (units.length >= COMMANDER.armyCapBase) {
      // Feed duplicate/fodder into matching family or random unit to diversify evolutions
      const match = units.find((u) => u.baseId === unitId);
      const carry = match || rng.stream('rewards').pick(units);
      const fodder = createUnit(unitId, 0, 0);
      applyAbsorb(carry, fodder, cores.includes('forge_core'), invEq);
      if (carry.readyToEvolve && !carry.evolutionId) {
        const evoId = rng.stream('rewards').pick(UNITS[carry.baseId].evolutions);
        evolveUnit(carry, evoId, relics);
        evoPicks[evoId] = (evoPicks[evoId] || 0) + 1;
      }
      return;
    }
    const def = UNITS[unitId];
    const u = createUnit(unitId, units.length % 3, def.preferredCol);
    u.currentHp = computeEffectiveStats(u, relics).maxHp;
    units.push(u);
  };

  for (let w = 1; w <= WAVES.length && alive; w++) {
    // Simple smart bot: spin paying real lockFee & clear matched locks on win
    while (true) {
      const lockFee = slot.locks.filter(Boolean).length * COMMANDER.lockCost;
      const cost = eco.spinCost + lockFee;
      if (eco.gold < cost) break;
      spendGold(eco, cost);
      const res = spinMachine(slot, slotRng, { hasLuckyGear: relics.includes('lucky_gear') });
      totalSpins++;
      for (const [symId, count] of Object.entries(res.evaluation.shardGrants)) {
        const s = SYMBOLS[symId];
        if (s?.unitId) {
          const spawns = addShards(eco, s.unitId, count);
          for (let k = 0; k < spawns; k++) summon(s.unitId);
        }
      }
      eco.gold += res.evaluation.partialGold;
      for (const win of res.evaluation.wins) {
        totalMatches++;
        if (win.kind === 'jackpot') {
          eco.gold += 65;
          summon(rng.stream('rewards').pick(Object.keys(UNITS)));
        } else if (win.kind === 'treasure') {
          eco.gold += 40;
        } else if (win.unitId) {
          summon(win.unitId);
          if (cores.includes('echo_core') && slotRng.chance(0.35)) summon(win.unitId);
        }
      }
      if (res.evaluation.wins.length > 0) {
        for (const idx of res.evaluation.matchedCells) slot.locks[idx] = false;
      } else {
        slot.locks.fill(false);
        const wi = slot.grid.indexOf('wild');
        if (wi >= 0 && eco.gold >= 30) toggleLock(slot, wi);
      }
    }

    // Equip spare gear onto strongest unequipped unit
    while (invEq.length > 0) {
      const target = units.find((u) => !u.equipmentId);
      if (!target) break;
      target.equipmentId = invEq.shift();
    }

    const waveDef = WAVES[w - 1];
    const sim = createCombatSim(units, waveDef, relics, rng.stream('combat'));
    runCombatToEnd(sim, rng.stream('combat'));

    if (sim.outcome === 'win') {
      waveClears[w - 1]++;
      eco.gold += waveDef.goldReward;
      if (w === WAVES.length) {
        victories++;
      } else {
        const choices = generateRewardChoices({ wave: w, cores, relics }, rng.stream('rewards'));
        const pick = choices[0];
        if (pick.type === 'core') cores.push(pick.id);
        else if (pick.type === 'relic') relics.push(pick.id);
        else if (pick.type === 'equipment') invEq.push(pick.id);
        else if (pick.type === 'bundle') eco.gold += 45;
        else if (pick.type === 'unit_recruit') summon(pick.id);
      }
    } else if (waveDef.isJudgment || lives <= 1) {
      alive = false;
    } else {
      lives--;
      eco.gold += Math.round(waveDef.goldReward * 0.65);
      w--; // Retry same wave once
    }
  }
}

console.log(`FATEFORGE Balance Simulation (${RUNS} automated runs)`);
console.log('----------------------------------------------');
waveClears.forEach((c, i) => {
  console.log(`  Wave ${i + 1} (${WAVES[i].name.padEnd(24)}): ${((c / RUNS) * 100).toFixed(1)}% clear`);
});
console.log(`\n  Overall Victory Rate : ${((victories / RUNS) * 100).toFixed(1)}%`);
console.log(`  Avg Spins / Run      : ${(totalSpins / RUNS).toFixed(1)}`);
console.log(`  3-Match Rate / Spin  : ${((totalMatches / totalSpins) * 100).toFixed(1)}%`);
console.log(`  Evolution Picks      :`, evoPicks);
