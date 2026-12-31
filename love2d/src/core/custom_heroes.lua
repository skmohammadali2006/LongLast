-- LongLast LÖVE2D — Custom Hero Forge Creator (Persistent Save / Edit / Delete / Deploy)
local units_mod = require("src.core.units")
local json = require("src.core.json")

local M = {}
local FILE = "fateforge_custom_heroes_v1.json"
local mem_heroes = {}

M.CLASSES  = { "vanguard", "ironclad", "skirmisher", "arcanist", "warg", "wisp", "sunblade" }
M.ELEMENTS = { "", "fire", "frost", "venom" }
M.TRAITS   = { "loyal", "bloodthirsty", "protective", "greedy", "unstable", "cowardly" }
M.COLORS   = {
  { 0.96, 0.81, 0.37 }, { 0.22, 0.74, 0.97 }, { 0.98, 0.44, 0.52 }, { 0.29, 0.87, 0.50 },
  { 0.66, 0.33, 0.97 }, { 0.98, 0.45, 0.09 }, { 0.96, 0.93, 0.86 }, { 0.16, 0.20, 0.28 },
}
M.CRESTS = { "*", "+", "#", "^", "O", "X" }
M.MAX_POINTS = 10
M.BASE_FORGE_COST = 10
M.EDIT_FORGE_COST = 5

function M.compute_cost(hero, is_edit)
  local st = type(hero and hero.stats) == "table" and hero.stats or {}
  local used = math.max(0, math.floor(tonumber(st.hp) or 0))
    + math.max(0, math.floor(tonumber(st.atk) or 0))
    + math.max(0, math.floor(tonumber(st.arm) or 0))
    + math.max(0, math.floor(tonumber(st.spd) or 0))
  local has_elem = (hero and hero.element and hero.element ~= "") and true or false
  if is_edit then
    return M.EDIT_FORGE_COST + (has_elem and 3 or 0)
  end
  return M.BASE_FORGE_COST + math.min(M.MAX_POINTS, used) + (has_elem and 5 or 0)
end

local function has_fs() return type(love) == "table" and love.filesystem ~= nil end

local function in_list(list, val)
  for i = 1, #list do if list[i] == val then return true end end
  return false
end

function M.load_all()
  local src = mem_heroes
  if has_fs() and love.filesystem.getInfo(FILE) then
    local raw = love.filesystem.read(FILE)
    local parsed = raw and json.decode(raw)
    if type(parsed) == "table" then mem_heroes = parsed; src = parsed end
  end
  local copy = {}
  for i, h in ipairs(src) do
    if type(h) == "table" then copy[#copy + 1] = h end
  end
  return copy
end

local function write_all(list)
  mem_heroes = list
  if has_fs() then love.filesystem.write(FILE, json.encode(list)) end
end

function M.save(hero)
  local name = tostring(hero.name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #name < 2 or #name > 18 then return false, "Name must be 2-18 chars" end
  local st = type(hero.stats) == "table" and hero.stats or {}
  local hp  = math.max(0, math.min(M.MAX_POINTS, math.floor(tonumber(st.hp)  or 0)))
  local atk = math.max(0, math.min(M.MAX_POINTS, math.floor(tonumber(st.atk) or 0)))
  local arm = math.max(0, math.min(M.MAX_POINTS, math.floor(tonumber(st.arm) or 0)))
  local spd = math.max(0, math.min(M.MAX_POINTS, math.floor(tonumber(st.spd) or 0)))
  if hp + atk + arm + spd > M.MAX_POINTS then return false, "Max " .. M.MAX_POINTS .. " stat points" end
  local list = M.load_all()
  local pIdx = math.floor(tonumber(hero.primaryIdx) or 1)
  local sIdx = math.floor(tonumber(hero.secondaryIdx) or 2)
  if pIdx < 1 or pIdx > #M.COLORS then pIdx = 1 end
  if sIdx < 1 or sIdx > #M.COLORS then sIdx = 2 end
  local entry = {
    id = hero.id or ("ch_" .. tostring(os.time()) .. "_" .. tostring(math.random(10, 99))),
    name = name,
    baseId = in_list(M.CLASSES, hero.baseId) and hero.baseId or "vanguard",
    element = in_list(M.ELEMENTS, hero.element) and hero.element or "",
    trait = in_list(M.TRAITS, hero.trait) and hero.trait or "loyal",
    primaryIdx = pIdx, secondaryIdx = sIdx,
    crest = in_list(M.CRESTS, hero.crest) and hero.crest or "*",
    stats = { hp = hp, atk = atk, arm = arm, spd = spd },
  }
  local replaced = false
  for i, h in ipairs(list) do
    if h.id == entry.id then list[i] = entry; replaced = true; break end
  end
  if not replaced then table.insert(list, 1, entry) end
  while #list > 12 do table.remove(list) end
  write_all(list)
  return true, entry
end

function M.delete(id)
  local next_list = {}
  for _, h in ipairs(M.load_all()) do
    if h.id ~= id then next_list[#next_list + 1] = h end
  end
  write_all(next_list)
  return next_list
end

function M.replace_all(list)
  if type(list) ~= "table" then return end
  local clean = {}
  for i = 1, math.min(12, #list) do
    if type(list[i]) == "table" then clean[#clean + 1] = list[i] end
  end
  write_all(clean)
end

function M.build_unit(hero, row, col)
  local u = units_mod.create_unit(hero.baseId or "vanguard", row or 1, col or 1, {
    advanced = true, trait = hero.trait or "loyal",
    element = (hero.element and hero.element ~= "") and hero.element or nil,
  })
  u.name = hero.name
  u.customHeroId = hero.id
  u.customCrest = hero.crest or "*"
  u.customPrimary = M.COLORS[hero.primaryIdx or 1] or M.COLORS[1]
  u.customSecondary = M.COLORS[hero.secondaryIdx or 2] or M.COLORS[2]
  local st = hero.stats or {}
  u.bonusStats.maxHp = (u.bonusStats.maxHp or 0) + (st.hp or 0) * 28
  u.bonusStats.attack = (u.bonusStats.attack or 0) + (st.atk or 0) * 5
  u.bonusStats.magicPower = (u.bonusStats.magicPower or 0) + (st.atk or 0) * 5
  u.bonusStats.armor = (u.bonusStats.armor or 0) + (st.arm or 0) * 4
  u.bonusStats.attackSpeed = (u.bonusStats.attackSpeed or 0) + (st.spd or 0) * 0.05
  u.currentHp = (u.currentHp or 120) + (st.hp or 0) * 28
  return u
end

return M
