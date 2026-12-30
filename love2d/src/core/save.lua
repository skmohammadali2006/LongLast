-- Versioned 3-Slot SaveManager with Backup Recovery & Meta/Settings Persistence
-- Uses love.filesystem inside LÖVE2D; falls back to in-memory store for headless tests.
local json = require("src.core.json")

local M = {}
M.VERSION = 2
local mem_store = {}

local function has_love_fs()
  return type(love) == "table" and love.filesystem ~= nil
end

local function write_raw(filename, data)
  if has_love_fs() then
    local ok = love.filesystem.write(filename, data)
    return ok
  else
    mem_store[filename] = data
    return true
  end
end

local function read_raw(filename)
  if has_love_fs() then
    if not love.filesystem.getInfo(filename) then return nil end
    local contents = love.filesystem.read(filename)
    return contents
  else
    return mem_store[filename]
  end
end

local function remove_raw(filename)
  if has_love_fs() then
    if love.filesystem.getInfo(filename) then love.filesystem.remove(filename) end
  else
    mem_store[filename] = nil
  end
end

function M.slot_key(slot)
  return "fateforge_slot_" .. tostring(slot or 1) .. "_v2.json"
end

function M.backup_key(slot)
  return "fateforge_slot_" .. tostring(slot or 1) .. "_v2.bak.json"
end

function M.save_run(slot, run_state)
  slot = slot or 1
  local payload = { version = M.VERSION, savedAt = os.time(), run = run_state }
  local encoded = json.encode(payload)
  local prev = read_raw(M.slot_key(slot))
  if prev then write_raw(M.backup_key(slot), prev) end
  return write_raw(M.slot_key(slot), encoded)
end

function M.load_run(slot)
  slot = slot or 1
  local raw = read_raw(M.slot_key(slot))
  if raw then
    local data = json.decode(raw)
    if data and data.version == M.VERSION and data.run then return data end
  end
  -- Recover from backup if primary is corrupt or missing
  local bak = read_raw(M.backup_key(slot))
  if bak then
    local data = json.decode(bak)
    if data and data.version == M.VERSION and data.run then
      return { version = data.version, savedAt = data.savedAt, run = data.run, recovered = true }
    end
  end
  return nil
end

function M.clear_run(slot)
  slot = slot or 1
  remove_raw(M.slot_key(slot))
  remove_raw(M.backup_key(slot))
end

function M.list_slots()
  local out = {}
  for s = 1, 3 do
    local d = M.load_run(s)
    out[s] = d and { slot = s, exists = true, wave = d.run.wave, commanderId = d.run.commanderId, mode = d.run.mode, savedAt = d.savedAt }
      or { slot = s, exists = false }
  end
  return out
end

function M.corrupt_primary_for_test(slot)
  write_raw(M.slot_key(slot or 1), "{CORRUPT_JSON!!!")
end

function M.default_meta()
  return {
    version = M.VERSION,
    bestWave = 0, wins = 0, runsPlayed = 0, embers = 30,
    totalEvolutions = 0,
    unlocks = {}, achievements = {},
    discoveredUnits = {}, discoveredEvolutions = {}, discoveredCores = {},
    profile = { username = "Forgemaster", bio = "Slot Tactician", avatar = "vanguard" },
    settings = { masterVol = 0.8, sfxEnabled = true, musicEnabled = true, shakeEnabled = true, showPopups = true, defaultSpeed = 1, showOdds = true, fullscreen = false },
  }
end

function M.load_battle_reports(account_id)
  local raw = read_raw("fateforge_battle_reports_v2.json")
  local list = {}
  if raw then
    local data = json.decode(raw)
    if type(data) == "table" then list = data end
  end
  if not account_id then return list end
  local out = {}
  for _, r in ipairs(list) do
    if type(r) == "table" and (not r.accountId or r.accountId == account_id) then
      out[#out + 1] = r
    end
  end
  return out
end

function M.save_battle_report(report)
  local list = M.load_battle_reports(nil)
  report.id = report.id or ("br_" .. tostring(os.time()) .. "_" .. tostring(math.random(100, 999)))
  report.savedAt = report.savedAt or os.time()
  table.insert(list, 1, report)
  while #list > 60 do table.remove(list) end
  write_raw("fateforge_battle_reports_v2.json", json.encode(list))
  return report
end

function M.merge_battle_reports(incoming)
  if type(incoming) ~= "table" then return M.load_battle_reports(nil) end
  local by_id = {}
  local order = {}
  local function add_item(r)
    if type(r) ~= "table" then return end
    local id = tostring(r.id or "")
    if id == "" then return end
    if not by_id[id] then order[#order + 1] = id end
    by_id[id] = r
  end
  for _, r in ipairs(M.load_battle_reports(nil)) do add_item(r) end
  for _, r in ipairs(incoming) do add_item(r) end
  local merged = {}
  for _, id in ipairs(order) do merged[#merged + 1] = by_id[id] end
  table.sort(merged, function(a, b)
    return (tonumber(a.savedAt) or 0) > (tonumber(b.savedAt) or 0)
  end)
  while #merged > 60 do table.remove(merged) end
  write_raw("fateforge_battle_reports_v2.json", json.encode(merged))
  return merged
end

function M.clear_battle_reports(account_id)
  if not account_id then
    remove_raw("fateforge_battle_reports_v2.json")
    return {}
  end
  local kept = {}
  for _, r in ipairs(M.load_battle_reports(nil)) do
    if type(r) == "table" and r.accountId and r.accountId ~= account_id then
      kept[#kept + 1] = r
    end
  end
  write_raw("fateforge_battle_reports_v2.json", json.encode(kept))
  return kept
end

function M.load_meta()
  local raw = read_raw("fateforge_meta_v2.json")
  if raw then
    local data = json.decode(raw)
    if data and data.version == M.VERSION then
      local def = M.default_meta()
      data.settings = data.settings or def.settings
      data.profile = data.profile or def.profile
      data.unlocks = type(data.unlocks) == "table" and data.unlocks or {}
      data.achievements = type(data.achievements) == "table" and data.achievements or {}
      data.discoveredUnits = type(data.discoveredUnits) == "table" and data.discoveredUnits or {}
      data.discoveredEvolutions = type(data.discoveredEvolutions) == "table" and data.discoveredEvolutions or {}
      data.discoveredCores = type(data.discoveredCores) == "table" and data.discoveredCores or {}
      data.bandagesCollected = tonumber(data.bandagesCollected) or 2
      data.bandagesRevived = tonumber(data.bandagesRevived) or 0
      data.discoveredBandage = data.discoveredBandage ~= false
      return data
    end
  end
  return M.default_meta()
end

function M.save_meta(meta_tbl)
  meta_tbl.version = M.VERSION
  return write_raw("fateforge_meta_v2.json", json.encode(meta_tbl))
end

return M
