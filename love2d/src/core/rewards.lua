-- Deduplicated Reward Choices & Forge Shop Offer Generator
local items = require("src.data.items")
local content = require("src.data.content")

local M = {}

local function sorted_keys(tbl)
  local ks = {}
  for k in pairs(tbl) do ks[#ks + 1] = k end
  table.sort(ks)
  return ks
end

function M.generate_reward_choices(state, rng)
  local pool = {}
  for _, cid in ipairs(sorted_keys(items.CORES)) do
    local owned = false
    for _, x in ipairs(state.cores or {}) do if x == cid then owned = true end end
    if not owned then
      local c = items.CORES[cid]
      pool[#pool + 1] = { type = "core", id = cid, name = c.name, rarity = c.rarity, color = c.color, desc = c.desc }
    end
  end
  for _, rid in ipairs(sorted_keys(items.RELICS)) do
    local owned = false
    for _, x in ipairs(state.relics or {}) do if x == rid then owned = true end end
    if not owned then
      local r = items.RELICS[rid]
      pool[#pool + 1] = { type = "relic", id = rid, name = r.name, rarity = r.rarity, color = r.color, desc = r.desc }
    end
  end
  for _, eid in ipairs(sorted_keys(items.EQUIPMENT)) do
    local eq = items.EQUIPMENT[eid]
    pool[#pool + 1] = { type = "equipment", id = eid, name = eq.name, rarity = eq.rarity, color = eq.color, desc = eq.desc }
  end
  for _, uid in ipairs(content.UNIT_ORDER) do
    local u = content.UNITS[uid]
    pool[#pool + 1] = { type = "unit_recruit", id = uid, name = "Recruit " .. u.name, rarity = u.rarity, color = u.color, desc = "Deploy " .. u.name .. " (" .. u.role .. ")." }
  end
  pool[#pool + 1] = { type = "bundle", id = "supply_bundle", name = "Supply Crate", rarity = "uncommon", color = { 0.96, 0.82, 0.28 }, desc = "+45g, +1 Reroll, +1 Wild & +1 Bandage." }
  pool[#pool + 1] = { type = "bandage", id = "bandage_pack", name = "Health Bandage Pack", rarity = "common", color = { 0.29, 0.87, 0.50 }, desc = "+3 Health Bandages to revive fallen heroes!" }

  local shuffled = rng:shuffle(pool)
  local choices = {}
  local seen = {}
  for _, item in ipairs(shuffled) do
    local key = item.type .. ":" .. item.id
    if not seen[key] then
      seen[key] = true
      choices[#choices + 1] = item
      if #choices >= 3 then break end
    end
  end
  return choices
end

function M.generate_shop_offers(state, rng, opts)
  opts = opts or {}
  local disc = opts.discountMult or 1.0
  local count = opts.extraSlot and 4 or 3
  local offers = {}
  local rewards = M.generate_reward_choices(state, rng)

  for i = 1, math.min(count, #rewards) do
    local r = rewards[i]
    local base_cost = (r.type == "core") and 72 or (r.type == "relic") and 48 or (r.type == "equipment") and 42 or 52
    offers[#offers + 1] = {
      type = r.type, id = r.id, name = r.name, desc = r.desc, color = r.color,
      cost = math.max(15, math.floor(base_cost * disc + 0.5)), bought = false,
    }
  end
  if #offers < count then
    offers[#offers + 1] = {
      type = "bandage", id = "bandage_pair", name = "+2 Bandages", desc = "Revive fallen heroes mid-fight!",
      color = { 0.29, 0.87, 0.50 }, cost = math.max(14, math.floor(26 * disc)), bought = false,
    }
  end
  if #offers < count then
    offers[#offers + 1] = {
      type = "nudge", id = "nudge_pack", name = "Nudge Pair", desc = "+2 Nudge charges for reels.",
      color = { 0.78, 0.82, 0.90 }, cost = math.max(15, math.floor(30 * disc)), bought = false,
    }
  end

  local contract_unit = rng:pick(content.UNIT_ORDER)
  local cu = content.UNITS[contract_unit]
  local contract = {
    unitId = contract_unit,
    name = "Advanced " .. cu.name .. " Contract",
    desc = "Recruit an ADV " .. cu.name .. " (2 Imprint slots, +12% stats).",
    cost = math.max(30, math.floor(68 * disc + 0.5)),
    accepted = false,
  }
  return { offers = offers, contract = contract }
end

return M
