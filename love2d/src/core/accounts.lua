-- FATEFORGE LÖVE2D — Offline-First Account, Profile, Store & Persistent Battle Reports Manager
local json = require("src.core.json")
local store_cat = require("src.data.store_catalog")

local M = {}
local ACC_FILE = "fateforge_accounts_v1.json"
local ACT_FILE = "fateforge_active_account_v1.txt"
local REP_FILE = "fateforge_bug_reports_v1.json"
local mem_accounts = {}
local mem_active = "guest"
local mem_bugs = {}

local function has_fs() return type(love) == "table" and love.filesystem ~= nil end

local function copy_list(src)
  local out = {}
  for i, v in ipairs(src or {}) do out[i] = v end
  return out
end

local function hash_secret(s)
  local str = "FF_SALT::" .. tostring(s or "")
  local h = 2166136261
  for i = 1, #str do
    h = ((h * 33) + str:byte(i)) % 4294967296
  end
  return string.format("%08x", h)
end

local function read_all()
  if has_fs() and love.filesystem.getInfo(ACC_FILE) then
    local raw = love.filesystem.read(ACC_FILE)
    local d = raw and json.decode(raw)
    if type(d) == "table" then mem_accounts = d; return d end
  end
  return mem_accounts
end

local function write_all(map)
  mem_accounts = map
  if has_fs() then love.filesystem.write(ACC_FILE, json.encode(map)) end
end

local function default_account(name, is_guest)
  local owned = { "theme_plum" }
  for _, e in ipairs(store_cat.FREE_EMOTES) do owned[#owned + 1] = e end
  return {
    id = is_guest and "guest" or ("acc_" .. tostring(name):lower():gsub("[^a-z0-9_]", "")),
    username = name or "Guest",
    isGuest = is_guest and true or false,
    passHash = "",
    avatar = "vanguard",
    frameColor = 1,
    titleBadge = "Forge Knight",
    bio = "Forge Challenger",
    activeCustomHeroId = nil,
    level = 1, xp = 0, embers = 120,
    ownedItems = owned,
    equippedTheme = "theme_plum",
    stats = { runs = 0, wins = 0, bestWave = 0 },
  }
end

local function hydrate(acc)
  if not acc then return default_account("Guest", true) end
  local def = default_account(acc.username or "Guest", acc.isGuest)
  for k, v in pairs(def) do if acc[k] == nil then acc[k] = v end end
  return acc
end

function M.get_active()
  local all = read_all()
  local id = mem_active
  if has_fs() and love.filesystem.getInfo(ACT_FILE) then
    local r = love.filesystem.read(ACT_FILE)
    if r and #r > 0 then id = r:gsub("%s+", ""); mem_active = id end
  end
  if all[id] then return hydrate(all[id]) end
  return default_account("Guest", true)
end

function M.save(acc)
  if not acc then return end
  local all = read_all()
  all[acc.id] = acc
  write_all(all)
  mem_active = acc.id
  if has_fs() then love.filesystem.write(ACT_FILE, acc.id) end
end

function M.list()
  local out = {}
  for _, a in pairs(read_all()) do out[#out + 1] = hydrate(a) end
  table.sort(out, function(a, b) return (a.username or "") < (b.username or "") end)
  return out
end

function M.sign_up(username, password)
  local name = tostring(username or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #name < 2 or #name > 18 then return false, "Username 2-18 chars" end
  if #tostring(password or "") < 3 then return false, "Password min 3 chars" end
  local all = read_all()
  local id = "acc_" .. name:lower():gsub("[^a-z0-9_]", "")
  if all[id] then return false, "Username already exists" end
  local acc = default_account(name, false)
  acc.passHash = hash_secret(password)
  all[id] = acc
  write_all(all)
  mem_active = id
  if has_fs() then love.filesystem.write(ACT_FILE, id) end
  return true, acc
end

function M.sign_in(username, password)
  local name = tostring(username or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local id = "acc_" .. name:lower():gsub("[^a-z0-9_]", "")
  local acc = read_all()[id]
  if not acc then return false, "Account not found" end
  if acc.passHash ~= hash_secret(password) then return false, "Wrong password" end
  mem_active = id
  if has_fs() then love.filesystem.write(ACT_FILE, id) end
  return true, hydrate(acc)
end

function M.switch(id)
  if id == "guest" then
    mem_active = "guest"
    if has_fs() then love.filesystem.write(ACT_FILE, "guest") end
    return true, M.get_active()
  end
  local acc = read_all()[id]
  if not acc then return false, "Account not found" end
  mem_active = id
  if has_fs() then love.filesystem.write(ACT_FILE, id) end
  return true, hydrate(acc)
end

function M.rename(acc, new_name)
  local clean = tostring(new_name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #clean < 2 or #clean > 18 then return false, "Username 2-18 chars" end
  if acc.isGuest then
    acc.username = clean; M.save(acc); return true, acc
  end
  local all = read_all()
  local new_id = "acc_" .. clean:lower():gsub("[^a-z0-9_]", "")
  if new_id ~= acc.id and all[new_id] then return false, "Name already taken" end
  all[acc.id] = nil
  acc.id = new_id
  acc.username = clean
  all[new_id] = acc
  write_all(all)
  mem_active = new_id
  if has_fs() then love.filesystem.write(ACT_FILE, new_id) end
  return true, acc
end

function M.update_profile(acc, patch)
  if not acc then return false, "No account" end
  if patch.avatar then acc.avatar = patch.avatar end
  if patch.bio then acc.bio = tostring(patch.bio):sub(1, 48) end
  if patch.activeCustomHeroId ~= nil then acc.activeCustomHeroId = patch.activeCustomHeroId end
  M.save(acc)
  return true, acc
end

function M.change_password(acc, cur_pw, new_pw)
  if not acc or acc.isGuest then return false, "Create an account first" end
  if acc.passHash ~= hash_secret(cur_pw) then return false, "Wrong current password" end
  if #tostring(new_pw or "") < 3 then return false, "New password min 3 chars" end
  acc.passHash = hash_secret(new_pw)
  M.save(acc)
  return true
end

function M.sign_out()
  return M.switch("guest")
end

function M.owns(acc, item_id)
  for _, id in ipairs(acc.ownedItems or {}) do if id == item_id then return true end end
  return false
end

function M.buy_item(acc, item_id)
  local item = store_cat.find(item_id)
  if not item then return false, "Item not found" end
  acc.ownedItems = acc.ownedItems or copy_list(store_cat.FREE_EMOTES)
  if M.owns(acc, item_id) then
    if item.type == "theme" then acc.equippedTheme = item_id; M.save(acc) end
    return true, "equipped"
  end
  if (acc.embers or 0) < item.cost then return false, "Need " .. item.cost .. " Embers" end
  acc.embers = acc.embers - item.cost
  acc.ownedItems[#acc.ownedItems + 1] = item_id
  if item.type == "theme" then acc.equippedTheme = item_id end
  M.save(acc)
  return true, "bought"
end

function M.save_bug_report(text)
  local clean = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #clean < 4 then return false, "Enter at least 4 chars" end
  if has_fs() and love.filesystem.getInfo(REP_FILE) then
    local d = json.decode(love.filesystem.read(REP_FILE) or "[]")
    if type(d) == "table" then mem_bugs = d end
  end
  table.insert(mem_bugs, 1, { at = os.time(), text = clean })
  while #mem_bugs > 20 do table.remove(mem_bugs) end
  if has_fs() then love.filesystem.write(REP_FILE, json.encode(mem_bugs)) end
  return true, #mem_bugs
end

function M.bug_report_count()
  if has_fs() and love.filesystem.getInfo(REP_FILE) then
    local d = json.decode(love.filesystem.read(REP_FILE) or "[]")
    if type(d) == "table" then mem_bugs = d end
  end
  return #mem_bugs
end

return M
