/**
 * FATEFORGE — Economy Manager (Gold, Rerolls, Shards, Wild Tokens, Overclock Debt).
 */
import { COMMANDER } from '../data/content.js?v=45';

export function createEconomy() {
  return {
    gold: COMMANDER.startingGold,
    essence: 2, // Secondary currency for Shop rerolls
    nudges: 1,  // Manual reel nudge charges
    rerolls: COMMANDER.startingRerolls,
    wildTokens: COMMANDER.startingWildTokens,
    spinCost: COMMANDER.spinCost,
    colRerollCost: COMMANDER.colRerollCost,
    shards: {
      vanguard: 0,
      ironclad: 0,
      skirmisher: 0,
      arcanist: 0,
      warg: 0,
      wisp: 0,
    },
    overclockDebt: 0, // Applied as % enemy HP/ATK bonus on next wave
  };
}

export const SHARDS_PER_SUMMON = 4;

export function addShards(economy, unitId, amount = 1) {
  if (!(unitId in economy.shards)) economy.shards[unitId] = 0;
  economy.shards[unitId] += amount;
  let summons = 0;
  while (economy.shards[unitId] >= SHARDS_PER_SUMMON) {
    economy.shards[unitId] -= SHARDS_PER_SUMMON;
    summons++;
  }
  return summons;
}

export function spendGold(economy, amount) {
  if (economy.gold < amount) return false;
  economy.gold -= amount;
  return true;
}

export function spendColReroll(economy) {
  if (economy.rerolls > 0) {
    economy.rerolls -= 1;
    return { ok: true, mode: 'charge' };
  }
  if (economy.gold >= economy.colRerollCost) {
    economy.gold -= economy.colRerollCost;
    return { ok: true, mode: 'gold' };
  }
  return { ok: false, reason: `Need 1 Reroll charge or ${economy.colRerollCost} Gold.` };
}
