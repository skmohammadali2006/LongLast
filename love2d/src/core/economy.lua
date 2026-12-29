-- Economy Manager (Gold, Essence, Rerolls, Nudges, Rotates, WildTokens, Shard Forging)
local M = {}
M.SHARDS_PER_SUMMON = 4

function M.create_economy()
  return {
    gold = 54,
    essence = 2,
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
