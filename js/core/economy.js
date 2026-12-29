/**
 * LongLast — Economy Manager (Gold, Rerolls, Shards, Wild Tokens, Overclock Debt).
 */
import { COMMANDER } from '../data/content.js';

export function createEconomy() {
  return {
    gold: COMMANDER.startingGold,
    essence: 2, // Secondary currency for Shop rerolls
    gems: 2,    // Astral Gems: Bosses / Jackpots -> Evolution Boost & Vault Chest
    coins: 3,   // Valor Coins: Match-3 / High Ranks -> War Tonic, Squad Heal & Army Cap
    bandages: 2, // Health Bandages: In-fight Revive (60% HP) or Emergency Heal (+45% HP)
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
  if (!unitId || unitId === '__proto__' || unitId === 'constructor' || unitId === 'prototype') return 0;
  const amt = Math.floor(Number(amount));
  if (!Number.isFinite(amt) || amt <= 0) return 0;
  if (!Object.prototype.hasOwnProperty.call(economy.shards, unitId)) economy.shards[unitId] = 0;
  economy.shards[unitId] += amt;
  let summons = 0;
  while (economy.shards[unitId] >= SHARDS_PER_SUMMON) {
    economy.shards[unitId] -= SHARDS_PER_SUMMON;
    summons++;
  }
  return summons;
}

export function spendGold(economy, amount) {
  const amt = Math.floor(Number(amount));
  if (!Number.isFinite(amt) || amt < 0) return false;
  if ((Number(economy.gold) || 0) < amt) return false;
  economy.gold -= amt;
  return true;
}

export function spendGems(economy, amount) {
  const amt = Math.floor(Number(amount));
  if (!Number.isFinite(amt) || amt < 0) return false;
  const bal = Math.max(0, Math.floor(Number(economy.gems) || 0));
  if (bal < amt) return false;
  economy.gems = bal - amt;
  return true;
}

export function spendCoins(economy, amount) {
  const amt = Math.floor(Number(amount));
  if (!Number.isFinite(amt) || amt < 0) return false;
  const bal = Math.max(0, Math.floor(Number(economy.coins) || 0));
  if (bal < amt) return false;
  economy.coins = bal - amt;
  return true;
}

export function addBandages(economy, amount = 1) {
  const amt = Math.floor(Number(amount));
  if (!Number.isFinite(amt) || amt <= 0) return 0;
  economy.bandages = Math.max(0, Math.floor(Number(economy.bandages) || 0)) + amt;
  return amt;
}

export function spendBandages(economy, amount = 1) {
  const amt = Math.floor(Number(amount));
  if (!Number.isFinite(amt) || amt < 0) return false;
  const bal = Math.max(0, Math.floor(Number(economy.bandages) || 0));
  if (bal < amt) return false;
  economy.bandages = bal - amt;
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
