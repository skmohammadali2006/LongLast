/**
 * FATEFORGE — Configurable 8-Payline Evaluator.
 * Handles:
 *  - 3x identical unit symbol (with Aether Wild substitution)
 *  - 3x Aether Wild = JACKPOT
 *  - 3x Forge Coin (with Wild substitution) = Treasure Jackpot
 *  - 2-of-a-kind fragments (units / treasure) so near-misses always grant value
 */
import { PAYLINES, SYMBOLS } from '../data/content.js';

export function evaluateGrid(grid, paylines = PAYLINES, symbols = SYMBOLS) {
  if (!Array.isArray(grid) || grid.length !== 9) {
    throw new Error('Slot grid must contain exactly 9 symbols');
  }

  const wins = [];
  const nearMisses = [];
  const matchedCellSet = new Set();

  for (const line of paylines) {
    const symDef = (id) => (Object.prototype.hasOwnProperty.call(symbols, id) ? symbols[id] : null);
    const syms = line.cells.map((idx) => grid[idx]);
    const wildCount = syms.filter((s) => symDef(s)?.category === 'wild').length;
    const nonWilds = syms.filter((s) => symDef(s)?.category !== 'wild');

    // Pure 3x Wild = JACKPOT
    if (wildCount === 3) {
      wins.push({
        lineId: line.id,
        label: line.label,
        cells: [...line.cells],
        symbolId: 'wild',
        kind: 'jackpot',
        wildsUsed: 3,
      });
      line.cells.forEach((c) => matchedCellSet.add(c));
      continue;
    }

    // All non-wilds match -> 3-of-a-kind match (skip inert hazard symbols!)
    const uniqueNonWilds = [...new Set(nonWilds)];
    if (uniqueNonWilds.length === 1) {
      const symId = uniqueNonWilds[0];
      const def = symDef(symId);
      if (!def || def.category === 'hazard') continue;
      wins.push({
        lineId: line.id,
        label: line.label,
        cells: [...line.cells],
        symbolId: symId,
        kind: def.category === 'treasure' ? 'treasure' : 'unit',
        unitId: def.unitId || null,
        wildsUsed: wildCount,
      });
      line.cells.forEach((c) => matchedCellSet.add(c));
      continue;
    }

    // Near-miss: 2-of-a-kind (exclude inert hazard symbols)
    if (wildCount === 1 && uniqueNonWilds.length === 2) {
      const candidate = uniqueNonWilds.find((s) => symDef(s)?.category === 'unit');
      if (candidate) {
        nearMisses.push({
          lineId: line.id,
          label: line.label,
          symbolId: candidate,
          kind: 'unit_shard',
        });
      }
    } else if (wildCount === 0 && nonWilds.length === 3) {
      const counts = Object.create(null);
      for (const s of nonWilds) counts[s] = (counts[s] || 0) + 1;
      for (const [symId, count] of Object.entries(counts)) {
        const def = symDef(symId);
        if (count === 2 && def && def.category !== 'hazard') {
          nearMisses.push({
            lineId: line.id,
            label: line.label,
            symbolId: symId,
            kind: def.category === 'treasure' ? 'treasure_partial' : 'unit_shard',
          });
        }
      }
    }
  }

  // Deduplicate near-miss payouts per symbol (1 shard per matching symbol per spin for crisp pacing)
  const shardGrants = {};
  let partialGold = 0;
  for (const nm of nearMisses) {
    if (nm.kind === 'treasure_partial') {
      partialGold += 5;
    } else if (nm.kind === 'unit_shard') {
      const sym = nm.symbolId;
      shardGrants[sym] = 1;
    }
  }
  partialGold = Math.min(10, partialGold);

  return {
    wins,
    nearMisses,
    shardGrants,
    partialGold,
    matchedCells: [...matchedCellSet],
  };
}
