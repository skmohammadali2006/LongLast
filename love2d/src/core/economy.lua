-- Economy Manager (Gold, Essence, Rerolls, Nudges, Rotates, WildTokens, Shard Forging)
local M = {}
M.SHARDS_PER_SUMMON = 4

function M.create_economy()
  return {
    gold = 54,
    essence = 2,
    gems = 2,   -- Astral Gems: Bosses / Jackpots -> Evolution Boost & Vault Chest
    coins = 3,  -- Valor Coins: Match-3 / Wave Clears -> War Tonic, Squad Heal & Army Cap
    bandages = 2, -- Health Bandages: In-fight Revive (60% HP) or Emergency Heal (+45% HP)
    rerolls = 2,
    nudges = 1,
    rotates = 1,
    wildTokens = 1,
    spinCost = 20,
    colRerollCost = 12,
    overclockDebt = 0,
    shards = {},
  }
end

function M.spend_gold(eco, amount)
  local n = tonumber(amount)
  if not n or n ~= n or n < 0 then return false end
  amount = math.floor(n)
  if (eco.gold or 0) < amount then return false end
  eco.gold = eco.gold - amount
  return true
end

function M.spend_gems(eco, amount)
  local n = tonumber(amount)
  if not n or n ~= n or n < 0 then return false end
  amount = math.floor(n)
  local bal = math.max(0, math.floor(tonumber(eco.gems) or 0))
  if bal < amount then return false end
  eco.gems = bal - amount
  return true
end

function M.spend_coins(eco, amount)
  local n = tonumber(amount)
  if not n or n ~= n or n < 0 then return false end
  amount = math.floor(n)
  local bal = math.max(0, math.floor(tonumber(eco.coins) or 0))
  if bal < amount then return false end
  eco.coins = bal - amount
  return true
end

function M.add_bandages(eco, amount)
  local n = math.floor(tonumber(amount) or 0)
  if n <= 0 then return 0 end
  eco.bandages = math.max(0, math.floor(tonumber(eco.bandages) or 0)) + n
  return n
end

function M.spend_bandages(eco, amount)
  local n = tonumber(amount)
  if not n or n ~= n or n < 0 then return false end
  amount = math.floor(n)
  local bal = math.max(0, math.floor(tonumber(eco.bandages) or 0))
  if bal < amount then return false end
  eco.bandages = bal - amount
  return true
end

function M.spend_col_reroll(eco)
  if eco.rerolls > 0 then
    eco.rerolls = eco.rerolls - 1
    return { ok = true, mode = "charge" }
  end
  if M.spend_gold(eco, eco.colRerollCost) then
    return { ok = true, mode = "gold" }
  end
  return { ok = false, reason = "Need 1 Reroll or " .. eco.colRerollCost .. "g." }
end

function M.add_shards(eco, unit_id, count)
  if not unit_id then return 0 end
  local n = tonumber(count)
  if not n or n ~= n or n <= 0 then return 0 end
  eco.shards[unit_id] = (eco.shards[unit_id] or 0) + math.floor(n)
  local spawns = 0
  while eco.shards[unit_id] >= M.SHARDS_PER_SUMMON do
    eco.shards[unit_id] = eco.shards[unit_id] - M.SHARDS_PER_SUMMON
    spawns = spawns + 1
  end
  return spawns
end

return M
