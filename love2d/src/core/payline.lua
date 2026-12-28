-- 8-Payline Evaluator (3-match, Wild substitution, 3x Wild Jackpot, 2-match Shards, Slag/Curse)
local items = require("src.data.items")

local M = {}

local function resolve_line(grid, cells)
  local a = items.SYMBOLS[grid[cells[1]]]
  local b = items.SYMBOLS[grid[cells[2]]]
  local c = items.SYMBOLS[grid[cells[3]]]
  if not a or not b or not c then return nil end

  -- Hazards & curses never form positive wins (curse triple triggers special penalty/reward)
  local syms = { a, b, c }
  local curse_count = 0
  local non_wild = {}
  local wild_count = 0
  for i = 1, 3 do
    local s = syms[i]
    if s.category == "wild" then
      wild_count = wild_count + 1
    elseif s.category == "hazard" then
      return nil
    elseif s.category == "curse" then
      curse_count = curse_count + 1
    else
      non_wild[#non_wild + 1] = s
    end
  end

  if curse_count == 3 then
    return { kind = "curse", label = "Rift Curse ×3", symId = "curse", cells = cells }
  end
  if curse_count > 0 then return nil end

  if wild_count == 3 then
    return { kind = "jackpot", label = "JACKPOT ×3", symId = "wild", cells = cells }
  end
  if #non_wild == 0 then return nil end

  local base = non_wild[1]
  for i = 2, #non_wild do
    if non_wild[i].id ~= base.id then return nil end
  end

  if base.category == "treasure" then
    return { kind = "treasure", label = "Coins ×3", symId = base.id, cells = cells }
  elseif base.category == "unit" then
    return { kind = "unit", label = base.name .. " ×3", symId = base.id, unitId = base.unitId, cells = cells }
  end
  return nil
end

function M.evaluate_grid(grid, opts)
  opts = opts or {}
  local wins = {}
  local matched = {}
  local matched_cells = {}
  local shard_grants = {}
  local pair_seen = {}
  local curse_triggers = 0

  for _, line in ipairs(items.PAYLINES) do
    local w = resolve_line(grid, line.cells)
    if w then
      if w.kind == "curse" then
        curse_triggers = curse_triggers + 1
      else
        w.lineId = line.id
        wins[#wins + 1] = w
        for _, idx in ipairs(line.cells) do
          if not matched[idx] then
            matched[idx] = true
            matched_cells[#matched_cells + 1] = idx
          end
        end
      end
    end
  end

  -- 2-match shard progress (at most 1 shard per unit symbol per spin)
  local partial_gold = 0
  if #wins == 0 then
    local counts = {}
    for i = 1, 9 do
      local sid = grid[i]
      local sym = items.SYMBOLS[sid]
      if sym and sym.category == "unit" then
        counts[sid] = (counts[sid] or 0) + 1
      end
    end
    for sid, cnt in pairs(counts) do
      if cnt >= 2 and not pair_seen[sid] then
        pair_seen[sid] = true
        shard_grants[sid] = 1
        partial_gold = partial_gold + 3
      end
    end
    if partial_gold > 10 then partial_gold = 10 end
    if partial_gold > 0 and opts.hasGoldenLedger then
      partial_gold = partial_gold + 5
    end
  end

  return {
    wins = wins,
    matchedCells = matched_cells,
    shardGrants = shard_grants,
    partialGold = partial_gold,
    curseTriggers = curse_triggers,
  }
end

return M
