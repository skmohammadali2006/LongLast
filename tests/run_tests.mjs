/**
 * FATEFORGE — Automated Unit & Integration Test Suite (Node.js).
 * Run: node tests/run_tests.mjs
 */
import assert from 'node:assert/strict';
import { validateContent } from '../js/core/registry.js';
import { RngService } from '../js/core/rng.js';
import { evaluateGrid } from '../js/core/payline.js';
import {
  createSlotState, spinMachine, toggleLock, rerollColumn, nudgeColumn, rotate2x2,
  convertCellToWild, getProbabilityTable, FORTUNE_THRESHOLD,
} from '../js/core/slot_engine.js';
import { evaluateAchievements } from '../js/core/achievements.js';
import { signUp, signIn, signOutToGuest, grantXp, buyStoreItem, hashSecret } from '../js/core/accounts.js';
import { generateShopOffers } from '../js/core/shop.js';
import { META_UPGRADES, loadMeta, saveMeta } from '../js/core/save.js';
import { createUnit, previewAbsorb, applyAbsorb, evolveUnit, computeEffectiveStats } from '../js/core/units.js';
import { createEconomy, addShards } from '../js/core/economy.js';
import { generateRewardChoices } from '../js/core/rewards.js';
import { createCombatSim, runCombatToEnd } from '../js/core/combat.js';
import { computeActiveBonds, generateMapChoices, buildEndlessWave, buildBossRushWave, getDailyChallenge } from '../js/core/map.js';
import { saveRun, loadRun, clearRun } from '../js/core/save.js';
import { WAVES } from '../js/data/content.js';

let passed = 0;
function test(name, fn) {
  fn();
  passed++;
  console.log(`  ✓ ${name}`);
}

console.log('FATEFORGE Automated Test Suite\n------------------------------');

test('Content registry validates cleanly with zero errors', () => {
  const res = validateContent();
  assert.equal(res.ok, true, res.errors.join('; '));
});

test('Seeded RNG produces identical sequences & split streams are independent', () => {
  const a = new RngService('TEST-42');
  const b = new RngService('TEST-42');
  const seqA = Array.from({ length: 10 }, () => a.stream('slot').next());
  const seqB = Array.from({ length: 10 }, () => b.stream('slot').next());
  assert.deepEqual(seqA, seqB);
  const c = new RngService('TEST-42');
  c.stream('combat').next(); // Must not disturb slot stream
  assert.equal(c.stream('slot').next(), seqA[0]);
});

test('Payline evaluator handles 3-match, Wild substitution, 3x Wild Jackpot, and 2-match Shards', () => {
  // Top row 3x Vanguard
  const g1 = ['vanguard', 'vanguard', 'vanguard', 'ironclad', 'skirmisher', 'arcanist', 'treasure', 'skirmisher', 'ironclad'];
  const e1 = evaluateGrid(g1);
  assert.ok(e1.wins.some((w) => w.lineId === 'row_0' && w.unitId === 'vanguard'));

  // Wild substitution on diagonal
  const g2 = ['arcanist', 'ironclad', 'skirmisher', 'ironclad', 'wild', 'treasure', 'skirmisher', 'vanguard', 'arcanist'];
  const e2 = evaluateGrid(g2);
  assert.ok(e2.wins.some((w) => w.lineId === 'diag_0' && w.unitId === 'arcanist' && w.wildsUsed === 1));

  // Pure 3x Wild Jackpot
  const g3 = ['wild', 'wild', 'wild', 'vanguard', 'ironclad', 'skirmisher', 'arcanist', 'treasure', 'vanguard'];
  const e3 = evaluateGrid(g3);
  assert.ok(e3.wins.some((w) => w.kind === 'jackpot'));

  // 2-of-a-kind Shards
  assert.ok((e1.shardGrants.skirmisher || 0) >= 0);
  const g4 = ['vanguard', 'vanguard', 'ironclad', 'skirmisher', 'arcanist', 'treasure', 'ironclad', 'skirmisher', 'arcanist'];
  const e4 = evaluateGrid(g4);
  assert.ok((e4.shardGrants.vanguard || 0) >= 1);
});

test('Slot engine respects MAX_LOCKS=2, column reroll, Wild conversion, and Fortune Charge', () => {
  const slot = createSlotState();
  const rng = new RngService('SLOT-LOCK').stream('slot');
  assert.equal(toggleLock(slot, 0).ok, true);
  assert.equal(toggleLock(slot, 4).ok, true);
  assert.equal(toggleLock(slot, 8).ok, false); // capped at 2

  const pinned0 = slot.grid[0];
  const pinned4 = slot.grid[4];
  spinMachine(slot, rng);
  assert.equal(slot.grid[0], pinned0);
  assert.equal(slot.grid[4], pinned4);

  slot.fortuneCharge = FORTUNE_THRESHOLD;
  const fRes = spinMachine(slot, rng);
  assert.equal(fRes.fortuneTriggered, true);
  assert.equal(slot.fortuneCharge, 0);
  assert.ok(fRes.grid.includes('wild'));

  const rr = rerollColumn(slot, 0, rng);
  assert.equal(rr.ok, true);
  assert.equal(slot.grid[0], pinned0); // Locked cell stays pinned

  const wc = convertCellToWild(slot, 1);
  assert.equal(wc.ok, true);
  assert.equal(slot.grid[1], 'wild');
});

test('Weighted RNG frequencies match configured Probability Lens within tolerance (10,000 draws)', () => {
  const slot = createSlotState();
  const rng = new RngService('DIST-TEST').stream('slot');
  const table = getProbabilityTable(slot);
  const counts = {};
  for (let i = 0; i < 1112; i++) {
    const r = spinMachine(slot, rng);
    if (r.fortuneTriggered) continue;
    for (const sym of r.grid) counts[sym] = (counts[sym] || 0) + 1;
  }
  const total = Object.values(counts).reduce((a, b) => a + b, 0);
  for (const e of table.entries) {
    const emp = (counts[e.id] || 0) / total;
    assert.ok(Math.abs(emp - e.probability) < 0.025, `Drift on ${e.id}: emp=${emp.toFixed(3)} vs exp=${e.probability.toFixed(3)}`);
  }
});

test('Unit locking blocks absorption; Forge Core boosts absorb; Evolution updates stats & branch', () => {
  const carry = createUnit('vanguard', 1, 2);
  const fodder = createUnit('vanguard', 0, 2);
  fodder.locked = true;
  assert.equal(previewAbsorb(carry, fodder, false).ok, false);

  fodder.locked = false;
  fodder.equipmentId = 'flame_blade';
  const basePrev = previewAbsorb(carry, fodder, false);
  const corePrev = previewAbsorb(carry, fodder, true);
  assert.ok(corePrev.gain.attack > basePrev.gain.attack);

  const inv = [];
  const res = applyAbsorb(carry, fodder, true, inv);
  assert.equal(res.ok, true);
  assert.deepEqual(inv, ['flame_blade']); // Equipment safely returned!
  assert.equal(carry.readyToEvolve, true);

  const ev = evolveUnit(carry, 'rift_berserker', ['ember_sigil']);
  assert.equal(ev.ok, true);
  assert.equal(carry.name, 'Rift Berserker');
  assert.ok(computeEffectiveStats(carry, ['ember_sigil']).attack > 40);
});

test('Economy shard forging converts 4 shards into a summon', () => {
  const eco = createEconomy();
  assert.equal(addShards(eco, 'arcanist', 3), 0);
  assert.equal(addShards(eco, 'arcanist', 1), 1);
  assert.equal(eco.shards.arcanist, 0);
});

test('Combat engine is deterministic and Gatebreaker boss triggers Phase 2', () => {
  const team = [
    createUnit('ironclad', 1, 2),
    createUnit('vanguard', 0, 2),
    createUnit('arcanist', 1, 0),
    createUnit('skirmisher', 2, 0),
  ];
  evolveUnit(team[0], 'aegis_sentinel', ['lifeblood_vial']);
  evolveUnit(team[1], 'rift_berserker', ['ember_sigil']);
  evolveUnit(team[2], 'sunweaver', ['whetstone']);
  evolveUnit(team[3], 'venom_stalker', ['whetstone']);
  team[1].equipmentId = 'flame_blade';
  team[3].equipmentId = 'aether_prism';

  const r1 = new RngService('BOSS-DET').stream('combat');
  const s1 = runCombatToEnd(createCombatSim(team, WAVES[5], ['lifeblood_vial', 'ember_sigil', 'whetstone'], r1), r1);

  const r2 = new RngService('BOSS-DET').stream('combat');
  const s2 = runCombatToEnd(createCombatSim(team, WAVES[5], ['lifeblood_vial', 'ember_sigil', 'whetstone'], r2), r2);

  assert.equal(s1.outcome, s2.outcome);
  assert.equal(Number(s1.time.toFixed(2)), Number(s2.time.toFixed(2)));
  const boss = s1.enemies.find((e) => e.isBoss);
  assert.ok(boss && boss.summonedPhase2, 'Gatebreaker should enter Phase 2 during battle');
});

test('Unit Bonding, Fate Debt Hunter, Destiny Engine, Blood Core & Reel Eater Boss work cleanly', () => {
  const team = [
    createUnit('ironclad', 1, 2),
    createUnit('vanguard', 0, 2),
    createUnit('arcanist', 1, 0),
    createUnit('skirmisher', 2, 0),
  ];
  const bonds = computeActiveBonds(team);
  assert.ok(bonds.length >= 1, 'Adjacent Vanguard+Ironclad should form Guardian Bond');

  const r = new RngService('M2-TEST').stream('combat');
  const sim = createCombatSim(team, WAVES[11], [], r, {
    cores: ['blood_core'],
    destinyMod: 'overdrive',
    fateDebt: 0.35,
  });
  assert.ok(sim.enemies.length > WAVES[11].spawns.length, 'Fate Debt >= 30% should spawn Debt Hunter');
  assert.equal(sim.biomeId, 'frostveil_citadel');
  assert.equal(sim.burnMult, 1.25);

  const mapChoices = generateMapChoices(2, new RngService('MAP').stream('rewards'));
  assert.equal(mapChoices.length, 3);
  const w13 = buildEndlessWave(13);
  assert.equal(w13.wave, 13);
  assert.ok(w13.scale > WAVES[11].scale);

  runCombatToEnd(sim, r);
  const re = sim.enemies.find((e) => e.enemyId === 'reel_eater');
  assert.ok(re, 'Wave 12 must spawn The Reel Eater boss');
});

test('Warg & Wisp families, evolutions, Pack/Chrono Cores, Boss Rush & Daily Challenge work', () => {
  const warg = createUnit('warg', 1, 2);
  const wisp = createUnit('wisp', 1, 0);
  const arc = createUnit('arcanist', 0, 0);
  const bonds = computeActiveBonds([warg, wisp, arc]);
  assert.ok(bonds.some((b) => b.bond.id === 'spirit_link'), 'Adjacent Arcanist+Wisp should activate Spirit Link');

  assert.equal(evolveUnit(warg, 'fang_stalker', []).ok, true);
  assert.equal(evolveUnit(wisp, 'soul_reaver', []).ok, true);
  warg.equipmentId = 'vampiric_fang';
  wisp.equipmentId = 'stormfeather';

  const r = new RngService('M3-TEST').stream('combat');
  const sim = createCombatSim([warg, wisp, arc], buildBossRushWave(1), [], r, {
    cores: ['pack_core', 'chrono_core'],
  });
  assert.ok(sim.allies[0].energy >= 55, 'Chrono Core should grant +35 starting energy');
  runCombatToEnd(sim, r);
  assert.ok(sim.done);

  const d1 = getDailyChallenge(new Date('2026-12-27T00:00:00Z'));
  const d2 = getDailyChallenge(new Date('2026-12-27T18:00:00Z'));
  assert.equal(d1.seed, d2.seed);
  assert.equal(d1.rule.id, d2.rule.id);
});

test('Reel Nudge, Advanced Imprints, Forge Shop & Meta-Progression Tree all work', () => {
  // Nudge wraps column 0 down cleanly
  const slot = createSlotState();
  slot.grid = ['vanguard', 'ironclad', 'warg', 'arcanist', 'wisp', 'skirmisher', 'treasure', 'wild', 'slag'];
  const ng = nudgeColumn(slot, 0);
  assert.equal(ng.ok, true);
  assert.equal(slot.grid[0], 'treasure');
  assert.equal(slot.grid[3], 'vanguard');
  assert.equal(slot.grid[6], 'arcanist');

  // 2x2 clockwise rotation
  const rSlot = createSlotState();
  rSlot.grid = ['A', 'B', 'X', 'D', 'C', 'Y', 'Z', 'W', 'Q'];
  const rot = rotate2x2(rSlot, 0);
  assert.equal(rot.ok, true);
  assert.equal(rSlot.grid[0], 'D');
  assert.equal(rSlot.grid[1], 'A');
  assert.equal(rSlot.grid[4], 'B');
  assert.equal(rSlot.grid[3], 'C');

  // Achievements trigger cleanly
  const mockMeta = { bestWave: 6, wins: 0, runsPlayed: 1, discoveredUnits: ['vanguard'], discoveredEvolutions: ['rift_berserker'], discoveredCores: [] };
  const unlocked = evaluateAchievements(mockMeta, { jackpots: 1 });
  assert.ok(unlocked.length >= 3);

  // Offline Accounts (Sign Up, Hash, Sign In, XP Level Up, Store Buy & Equip)
  const accStore = new Map();
  const aMock = { getItem: (k) => (accStore.has(k) ? accStore.get(k) : null), setItem: (k, v) => accStore.set(k, v), removeItem: (k) => accStore.delete(k) };
  const su = signUp('Tester', 'pass123', aMock);
  assert.equal(su.ok, true);
  assert.notEqual(su.account.passHash, 'pass123');
  assert.ok(su.account.passHash.startsWith('ff2$'));
  const [, storedSalt] = su.account.passHash.split('$');
  assert.equal(su.account.passHash, hashSecret('pass123', storedSalt));
  assert.notEqual(su.account.passHash, hashSecret('pass123'));
  assert.equal(signIn('Tester', 'wrong', aMock).ok, false);
  assert.equal(signIn('Tester', 'pass123', aMock).ok, true);
  const lvl = grantXp(su.account, 150);
  assert.equal(lvl.leveledUp, true);
  assert.equal(su.account.level, 2);
  const bought = buyStoreItem(su.account, 'theme_obsidian', aMock);
  assert.equal(bought.ok, true);
  assert.equal(su.account.equippedTheme, 'theme_obsidian');
  assert.equal(signOutToGuest(aMock).isGuest, true);

  // Advanced summon has 2 Imprint slots & Absorb rolls an Imprint
  const adv = createUnit('vanguard', 1, 2, { advanced: true });
  assert.equal(adv.imprintSlots, 2);
  const f1 = createUnit('warg', 0, 2);
  const f2 = createUnit('wisp', 0, 1);
  const r = new RngService('IMPRINT-TEST').stream('rewards');
  const res1 = applyAbsorb(adv, f1, false, [], r);
  const res2 = applyAbsorb(adv, f2, false, [], r);
  assert.ok(res1.imprint);
  assert.ok(adv.imprints.length >= 1 && adv.imprints.length <= 2);

  // Shop offers + extra slot + discount + deferrable contract
  const shop = generateShopOffers({ wave: 2, cores: [], relics: [] }, r, { extraSlot: true, discountMult: 0.85 });
  assert.equal(shop.offers.length, 4);
  assert.ok(shop.contract && shop.contract.unitId);

  // Meta upgrades persist cleanly
  const map = new Map();
  const mockStore = { getItem: (k) => (map.has(k) ? map.get(k) : null), setItem: (k, v) => map.set(k, v), removeItem: (k) => map.delete(k) };
  assert.ok(META_UPGRADES.length >= 6);
  saveMeta({ runsPlayed: 1, wins: 1, bestWave: 8, embers: 75, unlocks: ['start_nudge'] }, mockStore);
  const loaded = loadMeta(mockStore);
  assert.equal(loaded.embers, 75);
  assert.ok(loaded.unlocks.includes('start_nudge'));
});

test('Reward generator produces 3 distinct choices', () => {
  const rng = new RngService('REW-TEST').stream('rewards');
  const mock = { wave: 2, cores: ['echo_core'], relics: ['ember_sigil'] };
  const choices = generateRewardChoices(mock, rng);
  assert.equal(choices.length, 3);
  const keys = new Set(choices.map((c) => `${c.type}:${c.id}`));
  assert.equal(keys.size, 3);
});

test('SaveManager round-trips versioned saves and recovers from corrupt primary', () => {
  const map = new Map();
  const mockStore = {
    getItem: (k) => (map.has(k) ? map.get(k) : null),
    setItem: (k, v) => map.set(k, v),
    removeItem: (k) => map.delete(k),
  };
  assert.equal(saveRun({ wave: 2, units: [{ uid: 'u_1' }] }, mockStore).ok, true);
  assert.equal(saveRun({ wave: 3, units: [{ uid: 'u_1' }] }, mockStore).ok, true);
  // Corrupt primary save -> must recover wave 2 backup
  map.set('fateforge_save_v2', '{bad json');
  const rec = loadRun(mockStore);
  assert.ok(rec);
  assert.equal(rec.recovered, true);
  assert.equal(rec.run.wave, 2);
  clearRun(mockStore);
  assert.equal(loadRun(mockStore), null);
});

console.log(`\nALL ${passed} TESTS PASSED.`);
