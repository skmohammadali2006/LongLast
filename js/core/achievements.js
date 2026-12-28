/**
 * FATEFORGE — Persistent Achievements System.
 */
export const ACHIEVEMENTS = [
  { id: 'first_win', name: 'First Blood', desc: 'Clear any wave.', check: (ctx) => ctx.bestWave >= 1 },
  { id: 'gate_slayer', name: 'Gatebreaker Down', desc: 'Defeat The Gatebreaker.', check: (ctx) => ctx.bestWave >= 6 },
  { id: 'campaign_win', name: 'Forge Master', desc: 'Complete the 12-wave Campaign.', check: (ctx) => ctx.wins >= 1 },
  { id: 'jackpot', name: 'Lucky Pull', desc: 'Hit a 3× Wild Jackpot.', check: (ctx) => ctx.jackpots >= 1 },
  { id: 'evolver', name: 'Ascended', desc: 'Evolve a unit.', check: (ctx) => ctx.discoveredEvolutions.length >= 1 },
  { id: 'collector', name: 'Scholar', desc: 'Discover 4+ unit families.', check: (ctx) => ctx.discoveredUnits.length >= 4 },
  { id: 'core_hunter', name: 'Engine Architect', desc: 'Discover 3+ Cores.', check: (ctx) => ctx.discoveredCores.length >= 3 },
  { id: 'high_roller', name: 'Veteran', desc: 'Play 3+ runs.', check: (ctx) => ctx.runsPlayed >= 3 },
];

export function evaluateAchievements(meta, extra = {}) {
  const ctx = {
    bestWave: meta.bestWave || 0,
    wins: meta.wins || 0,
    runsPlayed: meta.runsPlayed || 0,
    discoveredUnits: meta.discoveredUnits || [],
    discoveredEvolutions: meta.discoveredEvolutions || [],
    discoveredCores: meta.discoveredCores || [],
    jackpots: extra.jackpots || meta.jackpots || 0,
  };
  const unlocked = new Set(meta.achievements || []);
  const newly = [];
  for (const a of ACHIEVEMENTS) {
    if (!unlocked.has(a.id) && a.check(ctx)) {
      unlocked.add(a.id);
      newly.push(a);
    }
  }
  meta.achievements = [...unlocked];
  return newly;
}
