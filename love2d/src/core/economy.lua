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
  amount = math.floor(amount or 0)
  if eco.gold < amount then return false end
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
  eco.shards[unit_id] = (eco.shards[unit_id] or 0) + (count or 1)
  local spawns = 0
  while eco.shards[unit_id] >= M.SHARDS_PER_SUMMON do
    eco.shards[unit_id] = eco.shards[unit_id] - M.SHARDS_PER_SUMMON
    spawns = spawns + 1
  end
  return spawns
end

return M
