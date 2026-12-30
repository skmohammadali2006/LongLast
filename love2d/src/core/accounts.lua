-- LongLast LÖVE2D — Offline-First Account, Profile, Store & Persistent Battle Reports Manager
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

local ALLOWED_AVATARS = {
  vanguard = true, ironclad = true, skirmisher = true, arcanist = true, sunweaver = true, warg = true,
  obsidian_guard = true, venom_stalker = true, rift_berserker = true, alpha_dire = true,
}
local ALLOWED_TITLES = { ["Forge Knight"] = true, ["Slot Master"] = true, ["Boss Slayer"] = true, ["Arcane Ace"] = true, ["Mythic Hunter"] = true, ["Arena Legend"] = true }

local function make_account_id(name)
  local slug = tostring(name or ""):lower():gsub("[^a-z0-9_]", "")
  if #slug < 2 or slug == "guest" then return nil end
  return "acc_" .. slug
end

local function legacy_hash(s)
  local str = "FF_SALT::" .. tostring(s or "")
  local h = 2166136261
  for i = 1, #str do h = ((h * 33) + str:byte(i)) % 4294967296 end
  return string.format("%08x", h)
end

local function mix_round(str, salt)
  local h1, h2 = 2166136261, 3141592653
  local full = "LL2::" .. salt .. "::" .. str
  for i = 1, #full do
    local b = full:byte(i)
    h1 = ((h1 * 16777619) + b + i) % 4294967296
    h2 = ((h2 * 2246822519) + b + (h1 % 65537)) % 4294967296
  end
  return string.format("%08x%08x", h1, h2)
end

local function hash_secret(s, salt)
  local use_salt = salt or string.format("%08x%08x", (os.time() * 1103515245) % 4294967296, math.floor((os.clock() * 1e6) + math.random(0, 65535)) % 4294967296)
  local d = mix_round(tostring(s or ""), use_salt)
  for r = 1, 32 do d = mix_round(d .. ":" .. r, use_salt) end
  return "ll2$" .. use_salt .. "$" .. d
end

local function safe_eq(a, b)
  a, b = tostring(a or ""), tostring(b or "")
  if #a ~= #b then return false end
  local diff = 0
  for i = 1, #a do if a:byte(i) ~= b:byte(i) then diff = diff + 1 end end
  return diff == 0
end

local function verify_secret(stored, pw)
  local h = tostring(stored or "")
  local salt = h:match("^ll2%$([^%$]+)%$")
  if salt then return safe_eq(h, hash_secret(pw, salt)), false end
  local ok = safe_eq(h, legacy_hash(pw))
  return ok, ok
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
  local owned = { "theme_plum", "sword_iron" }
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
    starterHeroId = nil,
    level = 1, xp = 0, embers = 120,
    ownedItems = owned,
    equippedTheme = "theme_plum",
    equippedSword = "sword_iron",
    bankedGems = 0,
    bankedCoins = 0,
    purchaseHistory = {},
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
  local id = make_account_id(name)
  if not id then return false, "Use 2+ letters/numbers" end
  local all = read_all()
  if all[id] then return false, "Username already exists" end
  local acc = default_account(name, false)
  acc.id = id
  acc.passHash = hash_secret(password)
  all[id] = acc
  write_all(all)
  mem_active = id
  if has_fs() then love.filesystem.write(ACT_FILE, id) end
  return true, acc
end

function M.sign_in(username, password)
  local name = tostring(username or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local id = make_account_id(name)
  if not id then return false, "Account not found" end
  local all = read_all()
  local acc = all[id]
  if not acc then return false, "Account not found" end
  local ok, upgrade = verify_secret(acc.passHash, password)
  if not ok then return false, "Wrong password" end
  if upgrade then
    acc.passHash = hash_secret(password)
    all[id] = acc
    write_all(all)
  end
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
  local new_id = make_account_id(clean)
  if not new_id then return false, "Use 2+ letters/numbers" end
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
  if patch.avatar and ALLOWED_AVATARS[patch.avatar] then
    local base_av = { vanguard = true, ironclad = true, skirmisher = true, arcanist = true, sunweaver = true, warg = true }
    local ok_av = base_av[patch.avatar]
    if not ok_av then
      for _, it in ipairs(store_cat.by_type("character")) do
        if it.sprite == patch.avatar and M.owns(acc, it.id) then ok_av = true; break end
      end
    end
    if ok_av then acc.avatar = patch.avatar end
  end
  if patch.frameColor then
    local fc = math.floor(tonumber(patch.frameColor) or 1)
    if fc >= 1 and fc <= 6 then acc.frameColor = fc end
  end
  if patch.titleBadge and ALLOWED_TITLES[patch.titleBadge] then acc.titleBadge = patch.titleBadge end
  if patch.bio ~= nil then acc.bio = tostring(patch.bio):sub(1, 48) end
  if patch.activeCustomHeroId ~= nil then acc.activeCustomHeroId = patch.activeCustomHeroId end
  if patch.equippedSword ~= nil then
    local sw = store_cat.find(patch.equippedSword)
    if sw and sw.type == "sword" and (sw.id == "sword_iron" or M.owns(acc, sw.id)) then
      acc.equippedSword = sw.id
    end
  end
  if patch.starterHeroId ~= nil then
    local sid = patch.starterHeroId
    if sid == false or sid == "" then
      acc.starterHeroId = nil
    else
      local item = store_cat.find(sid)
      if item and item.type == "character" and M.owns(acc, sid) then
        acc.starterHeroId = sid
      end
    end
  end
  M.save(acc)
  return true, acc
end

function M.change_password(acc, cur_pw, new_pw)
  if not acc or acc.isGuest then return false, "Create an account first" end
  local ok = verify_secret(acc.passHash, cur_pw)
  if not ok then return false, "Wrong current password" end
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

function M.buy_pack(acc, pack_id, active_eco)
  local pk = store_cat.find_pack(pack_id)
  if not pk or not acc then return false, "Pack not found" end
  acc.embers = math.max(0, math.floor(tonumber(acc.embers) or 0)) + (pk.embers or 0)
  if active_eco then
    active_eco.gems = math.max(0, math.floor(tonumber(active_eco.gems) or 0)) + (pk.gems or 0)
    active_eco.coins = math.max(0, math.floor(tonumber(active_eco.coins) or 0)) + (pk.coins or 0)
  else
    acc.bankedGems = math.max(0, math.floor(tonumber(acc.bankedGems) or 0)) + (pk.gems or 0)
    acc.bankedCoins = math.max(0, math.floor(tonumber(acc.bankedCoins) or 0)) + (pk.coins or 0)
  end
  acc.purchaseHistory = acc.purchaseHistory or {}
  local rid = "pur_" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
  table.insert(acc.purchaseHistory, 1, {
    receiptId = rid,
    id = pk.id,
    productId = pk.id,
    name = pk.name,
    category = (pk.kind == "bundle") and "bundle" or "currency_pack",
    price = pk.price,
    at = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    embers = pk.embers or 0,
    gems = pk.gems or 0,
    coins = pk.coins or 0,
    mode = "simulated_iap",
  })
  while #acc.purchaseHistory > 100 do table.remove(acc.purchaseHistory) end
  M.save(acc)
  return true, pk
end

function M.buy_item(acc, item_id)
  local item = store_cat.find(item_id)
  if not item then return false, "Item not found" end
  acc.ownedItems = acc.ownedItems or copy_list(store_cat.FREE_EMOTES)
  if M.owns(acc, item_id) then
    if item.type == "theme" then acc.equippedTheme = item_id; M.save(acc)
    elseif item.type == "sword" then acc.equippedSword = item_id; M.save(acc) end
    return true, "equipped"
  end
  local cost = tonumber(item.cost) or 0
  if cost < 0 then return false, "Invalid price" end
  local bal = math.max(0, math.floor(tonumber(acc.embers) or 0))
  if bal < cost then return false, "Need " .. cost .. " Embers" end
  acc.embers = bal - cost
  acc.ownedItems[#acc.ownedItems + 1] = item_id
  if item.type == "theme" then acc.equippedTheme = item_id
  elseif item.type == "sword" then acc.equippedSword = item_id end
  acc.purchaseHistory = acc.purchaseHistory or {}
  local cat = (item.type == "character" or item.type == "sword" or item.type == "emote" or item.type == "theme") and item.type or "other"
  table.insert(acc.purchaseHistory, 1, {
    receiptId = "pur_" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999)),
    id = item.id,
    productId = item.id,
    name = item.name,
    category = cat,
    price = tostring(cost) .. " Emb",
    at = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    embers = -cost,
    gems = 0,
    coins = 0,
    mode = "ember_store",
  })
  while #acc.purchaseHistory > 100 do table.remove(acc.purchaseHistory) end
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

function M.load_bugs()
  if has_fs() and love.filesystem.getInfo(REP_FILE) then
    local d = json.decode(love.filesystem.read(REP_FILE) or "[]")
    if type(d) == "table" then mem_bugs = d end
  end
  return mem_bugs
end

function M.replace_bugs(list)
  if type(list) ~= "table" then return end
  local clean = {}
  for i = 1, math.min(20, #list) do
    if type(list[i]) == "table" then clean[#clean + 1] = list[i] end
  end
  mem_bugs = clean
  if has_fs() then love.filesystem.write(REP_FILE, json.encode(mem_bugs)) end
end

function M.bug_report_count()
  return #M.load_bugs()
end

return M
