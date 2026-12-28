-- Data-driven Content Registry & Startup Validator
local items = require("src.data.items")
local content = require("src.data.content")
local meta = require("src.data.meta")

local M = {}

function M.validate()
  local errors = {}
  local function err(msg) errors[#errors + 1] = msg end

  -- Paylines
  for _, p in ipairs(items.PAYLINES) do
    if #p.cells ~= 3 then err("Payline " .. p.id .. " must have 3 cells") end
    for _, idx in ipairs(p.cells) do
      if idx < 1 or idx > 9 then err("Payline " .. p.id .. " invalid cell " .. tostring(idx)) end
    end
  end

  -- Symbols
  for id, sym in pairs(items.SYMBOLS) do
    if sym.id ~= id then err("Symbol key mismatch: " .. id) end
    if sym.unitId and not content.UNITS[sym.unitId] then
      err("Symbol " .. id .. " references missing unit " .. tostring(sym.unitId))
    end
  end

  -- Units & Evolutions
  for id, u in pairs(content.UNITS) do
    if u.id ~= id then err("Unit key mismatch: " .. id) end
    if not u.evolutions or #u.evolutions ~= 2 then
      err("Unit " .. id .. " must define 2 evolution branches")
    else
      for _, eid in ipairs(u.evolutions) do
        local evo = content.EVOLUTIONS[eid]
        if not evo then err("Unit " .. id .. " missing evolution " .. tostring(eid))
        elseif evo.baseId ~= id then err("Evolution " .. eid .. " baseId mismatch") end
      end
    end
  end

  -- Commanders
  for id, c in pairs(content.COMMANDERS) do
    if not content.UNITS[c.startingUnit] then
      err("Commander " .. id .. " missing startingUnit " .. tostring(c.startingUnit))
    end
    for _, rid in ipairs(c.startingRelics or {}) do
      if not items.RELICS[rid] then
        err("Commander " .. id .. " missing startingRelic " .. tostring(rid))
      end
    end
  end

  -- Waves & Spawns
  for _, w in ipairs(meta.WAVES) do
    if not content.BIOMES[w.biome] then err("Wave " .. w.wave .. " missing biome " .. tostring(w.biome)) end
    for _, sp in ipairs(w.spawns) do
      if sp.row < 0 or sp.row > 2 or sp.col < 0 or sp.col > 4 then
        err("Wave " .. w.wave .. " spawn out of bounds")
      end
      if sp.isBoss then
        if not content.BOSSES[sp.id] then err("Wave " .. w.wave .. " missing boss " .. tostring(sp.id)) end
      else
        if not content.ENEMIES[sp.id] then err("Wave " .. w.wave .. " missing enemy " .. tostring(sp.id)) end
      end
    end
  end

  return { ok = #errors == 0, errors = errors }
end

return M
