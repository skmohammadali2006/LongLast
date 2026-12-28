/**
 * FATEFORGE — Slot Engine (Weighted 3x3 machine with player agency).
 * Supports: Symbol Lock (up to 2 cells), Column Reroll, Overclock,
 * Fortune Charge (transparent bonus spin), Wild Conversion, and Probability Lens.
 */
import { SYMBOLS } from '../data/content.js?v=44';
import { evaluateGrid } from './payline.js?v=44';

export const MAX_LOCKS = 2;
export const FORTUNE_THRESHOLD = 100;

export function createSlotState() {
  return {
    grid: [
      'vanguard', 'skirmisher', 'ironclad',
      'arcanist', 'wild', 'vanguard',
      'ironclad', 'treasure', 'skirmisher',
    ],
    locks: Array(9).fill(false),
    fortuneCharge: 0,
    overclockActive: false,
    spinCount: 0,
    lastEvaluation: null,
    lastBoosted: false,
  };
}

/** Computes exact live normalized weights & probabilities for the Probability Lens. */
export function getProbabilityTable(slotState, hasLuckyGear = false) {
  const raw = Object.values(SYMBOLS).map((s) => {
    let w = s.weight;
    if (slotState.overclockActive) {
      if (s.category === 'wild') w *= 2.0;
      else if (s.category === 'treasure') w *= 1.45;
      else if (s.id === 'arcanist') w *= 1.35;
    }
    if (slotState.fortuneCharge >= FORTUNE_THRESHOLD) {
      if (s.category === 'wild') w *= 2.4;
      else if (s.category === 'treasure') w *= 1.25;
    }
    return { id: s.id, name: s.name, category: s.category, color: s.color, weight: w };
  });

  const total = raw.reduce((sum, e) => sum + e.weight, 0);
  const probs = raw.map((e) => ({
    ...e,
    probability: e.weight / total,
    pct: (e.weight / total) * 100,
  }));

  // Exact single-line match probability (including Wild substitution, skipping inert hazard)
  const wProb = probs.find((p) => p.id === 'wild')?.probability || 0;
  let singleLineWin = Math.pow(wProb, 3); // 3x Wild Jackpot
  for (const p of probs) {
    if (p.category === 'wild' || p.category === 'hazard') continue;
    singleLineWin += Math.pow(p.probability + wProb, 3) - Math.pow(wProb, 3);
  }

  return {
    entries: probs,
    singleLineWinPct: singleLineWin * 100,
    fortuneReady: slotState.fortuneCharge >= FORTUNE_THRESHOLD,
    overclockActive: slotState.overclockActive,
    fortuneGainMult: hasLuckyGear ? 1.4 : 1.0,
  };
}

function addFortune(slotState, baseAmount, hasLuckyGear = false) {
  const before = Math.min(FORTUNE_THRESHOLD, Math.max(0, Math.round(slotState.fortuneCharge || 0)));
  const mult = hasLuckyGear ? 1.4 : 1.0;
  const gain = Math.round(baseAmount * mult);
  const after = Math.min(FORTUNE_THRESHOLD, before + gain);
  slotState.fortuneCharge = after;
  return after - before;
}

function rollWeightedSymbol(rng, probTable) {
  return rng.weighted(probTable.entries.map((e) => ({ item: e.id, weight: e.weight })));
}

export function toggleLock(slotState, cellIndex) {
  if (cellIndex < 0 || cellIndex > 8) return { ok: false, reason: 'Invalid cell.' };
  if (slotState.locks[cellIndex]) {
    slotState.locks[cellIndex] = false;
    return { ok: true, locked: false };
  }
  const currentLocks = slotState.locks.filter(Boolean).length;
  if (currentLocks >= MAX_LOCKS) {
    return { ok: false, reason: `Maximum ${MAX_LOCKS} locked cells allowed.` };
  }
  slotState.locks[cellIndex] = true;
  return { ok: true, locked: true };
}

export function clearLocks(slotState) {
  slotState.locks.fill(false);
}

export function convertCellToWild(slotState, cellIndex) {
  if (cellIndex < 0 || cellIndex > 8) return { ok: false, reason: 'Invalid cell.' };
  if (slotState.grid[cellIndex] === 'wild') {
    return { ok: false, reason: 'Cell is already an Aether Wild.' };
  }
  slotState.grid[cellIndex] = 'wild';
  const evaluation = evaluateGrid(slotState.grid);
  slotState.lastEvaluation = evaluation;
  return { ok: true, evaluation };
}

/**
 * Performs a full 3x3 spin respecting locked cells, Overclock, and Fortune Charge.
 * Returns { grid, evaluation, fortuneTriggered, fortuneDelta }.
 */
export function spinMachine(slotState, rng, options = {}) {
  const { hasLuckyGear = false } = options;
  const fortuneTriggered = slotState.fortuneCharge >= FORTUNE_THRESHOLD;
  const table = getProbabilityTable(slotState, hasLuckyGear);

  const nextGrid = [...slotState.grid];
  for (let i = 0; i < 9; i++) {
    if (!slotState.locks[i]) {
      nextGrid[i] = rollWeightedSymbol(rng, table);
    }
  }

  // Transparent Fortune Charge perk: guarantees at least 1 unlocked cell becomes Aether Wild
  if (fortuneTriggered) {
    const unlocked = [];
    for (let i = 0; i < 9; i++) if (!slotState.locks[i]) unlocked.push(i);
    if (unlocked.length > 0) {
      const target = rng.pick(unlocked);
      nextGrid[target] = 'wild';
    }
    slotState.fortuneCharge = 0;
  }

  slotState.grid = nextGrid;
  slotState.spinCount += 1;
  slotState.lastBoosted = fortuneTriggered;

  const evaluation = evaluateGrid(nextGrid);
  slotState.lastEvaluation = evaluation;

  // Transparent Fortune Charge update (always clamped strictly to 0..100!)
  let fortuneDelta = 0;
  if (!fortuneTriggered) {
    const baseGain = evaluation.wins.length === 0 ? 25 : 15;
    fortuneDelta = addFortune(slotState, baseGain, hasLuckyGear);
  }

  return {
    grid: [...nextGrid],
    evaluation,
    fortuneTriggered,
    fortuneDelta,
    fortuneCharge: slotState.fortuneCharge,
  };
}

/** Rerolls one column (0, 1, or 2), preserving any locked cells inside that column. */
export function rerollColumn(slotState, colIndex, rng, options = {}) {
  if (colIndex < 0 || colIndex > 2) return { ok: false, reason: 'Invalid column.' };
  const { hasLuckyGear = false } = options;
  const table = getProbabilityTable(slotState, hasLuckyGear);

  const indices = [colIndex, colIndex + 3, colIndex + 6];
  let changed = 0;
  for (const idx of indices) {
    if (!slotState.locks[idx]) {
      slotState.grid[idx] = rollWeightedSymbol(rng, table);
      changed++;
    }
  }
  if (changed === 0) {
    return { ok: false, reason: 'All cells in this column are locked.' };
  }

  const evaluation = evaluateGrid(slotState.grid);
  slotState.lastEvaluation = evaluation;
  const fortuneDelta = slotState.fortuneCharge < FORTUNE_THRESHOLD ? addFortune(slotState, 10, hasLuckyGear) : 0;
  return { ok: true, grid: [...slotState.grid], evaluation, changed, fortuneDelta };
}

/**
 * Nudges the selected column DOWN by 1 slot (wrapping bottom -> top) and re-evaluates paylines.
 * Locked cells in the column stay pinned in place!
 */
export function nudgeColumn(slotState, cellIndex, hasLuckyGear = false) {
  if (cellIndex < 0 || cellIndex > 8) return { ok: false, reason: 'Invalid reel cell.' };
  const col = cellIndex % 3;
  const idxs = [col, col + 3, col + 6].filter((i) => !slotState.locks[i]);
  if (idxs.length < 2) return { ok: false, reason: 'Need at least 2 unlocked cells in column to nudge.' };

  const lastSym = slotState.grid[idxs[idxs.length - 1]];
  for (let k = idxs.length - 1; k > 0; k--) {
    slotState.grid[idxs[k]] = slotState.grid[idxs[k - 1]];
  }
  slotState.grid[idxs[0]] = lastSym;

  const evaluation = evaluateGrid(slotState.grid);
  slotState.lastEvaluation = evaluation;
  const fortuneDelta = slotState.fortuneCharge < FORTUNE_THRESHOLD ? addFortune(slotState, 6, hasLuckyGear) : 0;
  return { ok: true, col, grid: [...slotState.grid], evaluation, fortuneDelta };
}

/**
 * Rotates a 2x2 subgrid clockwise (topLeft must be 0, 1, 3, or 4) and re-evaluates paylines!
 */
export function rotate2x2(slotState, topLeftIdx, hasLuckyGear = false) {
  const valid = [0, 1, 3, 4];
  if (!valid.includes(topLeftIdx)) {
    return { ok: false, reason: 'Pick top-left of a 2×2 block (0, 1, 3, or 4).' };
  }
  const a = topLeftIdx;
  const b = topLeftIdx + 1;
  const c = topLeftIdx + 4;
  const d = topLeftIdx + 3;
  if ([a, b, c, d].some((i) => slotState.locks[i])) {
    return { ok: false, reason: 'Unlock cells in this 2×2 block before rotating.' };
  }
  const tmp = slotState.grid[a];
  slotState.grid[a] = slotState.grid[d];
  slotState.grid[d] = slotState.grid[c];
  slotState.grid[c] = slotState.grid[b];
  slotState.grid[b] = tmp;

  const evaluation = evaluateGrid(slotState.grid);
  slotState.lastEvaluation = evaluation;
  const fortuneDelta = slotState.fortuneCharge < FORTUNE_THRESHOLD ? addFortune(slotState, 6, hasLuckyGear) : 0;
  return { ok: true, grid: [...slotState.grid], evaluation, fortuneDelta };
}
