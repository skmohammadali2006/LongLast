-- 3x3 Slot Machine Engine (Locks, Col Reroll, Nudge, 2x2 Rotate, Wild Convert, Fortune, Overclock, Probability Lens)
local items = require("src.data.items")
local content = require("src.data.content")
local payline = require("src.core.payline")

local M = {}
M.MAX_LOCKS = 2
M.FORTUNE_THRESHOLD = 100

function M.create_slot_state()
  return {
    grid = { "vanguard", "skirmisher", "ironclad", "arcanist", "treasure", "vanguard", "ironclad", "wisp", "warg" },
    locks = { false, false, false, false, false, false, false, false, false },
    fortuneCharge = 0,
    overclockActive = false,
    lastEvaluation = { wins = {}, matchedCells = {}, shardGrants = {}, partialGold = 0, curseTriggers = 0 },
  }
end

function M.get_pool(slot, opts)
  opts = opts or {}
  local has_lucky = opts.hasLuckyGear
  local has_dominion = opts.hasDominion
  local favored = opts.favoredFamily
  local pool = {}

  for _, id in ipairs(items.SYMBOL_ORDER) do
    local sym = items.SYMBOLS[id]
    local w = sym.weight
    if slot.overclockActive then
      if sym.id == "wild" then w = w * 2.0
      elseif sym.id == "treasure" then w = w * 1.45
      elseif sym.id == "arcanist" then w = w * 1.35
      else w = w + (sym.overclockBonus or 0) end
    end
    if has_lucky then
      if sym.id == "wild" then w = w + 4 end
      if sym.id == "slag" then w = w - 3 end
    end
    if has_dominion and favored and sym.unitId then
      local udef = content.UNITS[sym.unitId]
      if udef and udef.family == favored then w = w + 6 end
    end
    if w < 1 then w = 1 end
    pool[#pool + 1] = { id = id, weight = w, name = sym.name, category = sym.category, color = sym.color }
  end
  return pool
end

function M.get_probability_table(slot, opts)
  local pool = M.get_pool(slot, opts)
  local total = 0
  for _, e in ipairs(pool) do total = total + e.weight end
  local entries = {}
  local single_line_win = 0
  local wild_p = 0
  for _, e in ipairs(pool) do
    local p = e.weight / total
    if e.id == "wild" then wild_p = p end
    entries[#entries + 1] = {
      id = e.id, name = e.name, category = e.category, color = e.color,
      weight = e.weight, pct = p * 100,
    }
  end
  for _, e in ipairs(entries) do
    if e.category == "unit" or e.category == "treasure" then
      local p = e.weight / total
      single_line_win = single_line_win + ((p + wild_p) ^ 3)
    end
  end
  single_line_win = math.min(0.95, single_line_win + (wild_p ^ 3))
  return {
    totalWeight = total,
    entries = entries,
    singleLineWinPct = single_line_win * 100,
  }
end

function M.toggle_lock(slot, idx)
  if idx < 1 or idx > 9 then return { ok = false, reason = "Invalid cell." } end
  if slot.locks[idx] then
    slot.locks[idx] = false
    return { ok = true, locked = false }
  end
  local count = 0
  for i = 1, 9 do if slot.locks[i] then count = count + 1 end end
  if count >= M.MAX_LOCKS then
    return { ok = false, reason = "Max " .. M.MAX_LOCKS .. " locks allowed." }
  end
  slot.locks[idx] = true
  return { ok = true, locked = true }
end

function M.clear_locks(slot)
  for i = 1, 9 do slot.locks[i] = false end
end

function M.spin_machine(slot, rng, opts)
  opts = opts or {}
  local pool = M.get_pool(slot, opts)
  local fortune_triggered = false
  if slot.fortuneCharge >= M.FORTUNE_THRESHOLD then
    fortune_triggered = true
    slot.fortuneCharge = 0
  end

  local unlocked = {}
  for i = 1, 9 do
    if not slot.locks[i] then
      slot.grid[i] = rng:weighted(pool)
      unlocked[#unlocked + 1] = i
    end
  end

  if fortune_triggered and #unlocked > 0 then
    local pick = rng:pick(unlocked)
    slot.grid[pick] = "wild"
  end

  local eval = payline.evaluate_grid(slot.grid, opts)
  slot.lastEvaluation = eval
  if #eval.wins == 0 then
    slot.fortuneCharge = math.min(M.FORTUNE_THRESHOLD, slot.fortuneCharge + (slot.overclockActive and 34 or 28))
  else
    slot.fortuneCharge = math.max(0, slot.fortuneCharge - 20)
  end

  local grid_copy = {}
  for i = 1, 9 do grid_copy[i] = slot.grid[i] end
  return { grid = grid_copy, evaluation = eval, fortuneTriggered = fortune_triggered }
end

function M.reroll_column(slot, col, rng, opts)
  if col < 1 or col > 3 then return { ok = false, reason = "Invalid column." } end
  local pool = M.get_pool(slot, opts)
  local changed = 0
  for r = 0, 2 do
    local idx = r * 3 + col
    if not slot.locks[idx] then
      slot.grid[idx] = rng:weighted(pool)
      changed = changed + 1
    end
  end
  if changed == 0 then return { ok = false, reason = "Column is fully locked." } end
  local eval = payline.evaluate_grid(slot.grid, opts)
  slot.lastEvaluation = eval
  local fdelta = 0
  if slot.fortuneCharge < M.FORTUNE_THRESHOLD then
    local add = opts and opts.hasLuckyGear and 14 or 10
    local before = slot.fortuneCharge
    slot.fortuneCharge = math.min(M.FORTUNE_THRESHOLD, before + add)
    fdelta = slot.fortuneCharge - before
  end
  return { ok = true, evaluation = eval, changed = changed, fortuneDelta = fdelta }
end

-- Shift unlocked cells in a column downward by 1 slot (wraps bottom -> top); locked cells stay pinned!
function M.nudge_column(slot, cell_idx, opts)
  if cell_idx < 1 or cell_idx > 9 then return { ok = false, reason = "Invalid cell." } end
  local col = ((cell_idx - 1) % 3) + 1
  local idxs = {}
  for r = 0, 2 do
    local idx = r * 3 + col
    if not slot.locks[idx] then idxs[#idxs + 1] = idx end
  end
  if #idxs < 2 then
    return { ok = false, reason = "Need 2+ unlocked cells in column to nudge." }
  end
  local last = slot.grid[idxs[#idxs]]
  for k = #idxs, 2, -1 do
    slot.grid[idxs[k]] = slot.grid[idxs[k - 1]]
  end
  slot.grid[idxs[1]] = last
  local eval = payline.evaluate_grid(slot.grid, opts)
  slot.lastEvaluation = eval
  local fdelta = 0
  if slot.fortuneCharge < M.FORTUNE_THRESHOLD then
    local add = opts and opts.hasLuckyGear and 9 or 6
    local before = slot.fortuneCharge
    slot.fortuneCharge = math.min(M.FORTUNE_THRESHOLD, before + add)
    fdelta = slot.fortuneCharge - before
  end
  return { ok = true, col = col, evaluation = eval, fortuneDelta = fdelta }
end

-- Rotate a 2x2 sub-block clockwise (top-left in {1,2,4,5})
function M.rotate_2x2(slot, tl, opts)
  local valid = { [1] = true, [2] = true, [4] = true, [5] = true }
  if not valid[tl] then return { ok = false, reason = "Invalid 2x2 anchor." } end
  local a, b, c, d = tl, tl + 1, tl + 4, tl + 3
  if slot.locks[a] or slot.locks[b] or slot.locks[c] or slot.locks[d] then
    return { ok = false, reason = "Unlock cells in 2x2 before rotating." }
  end
  local tmp = slot.grid[d]
  slot.grid[d] = slot.grid[c]
  slot.grid[c] = slot.grid[b]
  slot.grid[b] = slot.grid[a]
  slot.grid[a] = tmp
  local eval = payline.evaluate_grid(slot.grid, opts)
  slot.lastEvaluation = eval
  local fdelta = 0
  if slot.fortuneCharge < M.FORTUNE_THRESHOLD then
    local add = opts and opts.hasLuckyGear and 9 or 6
    local before = slot.fortuneCharge
    slot.fortuneCharge = math.min(M.FORTUNE_THRESHOLD, before + add)
    fdelta = slot.fortuneCharge - before
  end
  return { ok = true, evaluation = eval, fortuneDelta = fdelta }
end

function M.convert_to_wild(slot, idx, opts)
  if idx < 1 or idx > 9 then return { ok = false, reason = "Invalid cell." } end
  if slot.grid[idx] == "wild" then return { ok = false, reason = "Already Wild." } end
  slot.grid[idx] = "wild"
  local eval = payline.evaluate_grid(slot.grid, opts)
  slot.lastEvaluation = eval
  return { ok = true, evaluation = eval }
end

return M
