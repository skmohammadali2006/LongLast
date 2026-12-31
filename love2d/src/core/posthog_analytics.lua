-- LongLast — Lightweight Async PostHog EU Analytics Client (LÖVE2D)
-- Pre-configured for EU Cloud (https://eu.i.posthog.com, project 426058).
-- Paste your public write-only Project API Key (`phc_...`) below from:
--   https://eu.posthog.com/project/426058/settings/project
--
-- SECURITY: NEVER paste a personal API key (`phx_...`) in client code!
-- Defaults: ZERO PII (anonymous device ID), offline-safe, rate-limited.
local json = require("src.core.json")
local https_loader = require("src.core.https_loader")

local M = {
  api_key = "phc_nVXe2HgW37Nh2QUWDK2wpHUR2gSrYYiFwNr8GTXPhE3v",
  host = "https://eu.i.posthog.com",
  project_id = "426058",
  app_version = "1.0.1",
  max_events = 100,
}

local ID_FILE = "longlast_posthog_id_v1.txt"
local distinct_id = nil
local events_sent = 0
local last_screen = nil
local initialized = false

local function has_fs() return type(love) == "table" and love.filesystem ~= nil end

function M.is_personal_key(k)
  return tostring(k or ""):gsub("^%s+", ""):sub(1, 4) == "phx_"
end

function M.is_configured(k, h)
  local key = tostring(k ~= nil and k or M.api_key or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local host = tostring(h ~= nil and h or M.host or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if key == "" or M.is_personal_key(key) then return false end
  return key:sub(1, 4) == "phc_" and #key >= 20 and host:sub(1, 8) == "https://"
end

local id_seeded = false
local function make_id()
  if not id_seeded then
    id_seeded = true
    math.randomseed((os.time() or 0) + math.floor((os.clock() or 0) * 100000))
  end
  return string.format("ll_%x_%x", os.time() or 0, math.random(0, 65535) * 65536 + math.random(0, 65535))
end

function M.get_distinct_id()
  if distinct_id then return distinct_id end
  if has_fs() and love.filesystem.getInfo(ID_FILE) then
    local saved = love.filesystem.read(ID_FILE)
    if saved and #saved > 4 then distinct_id = saved; return saved end
  end
  distinct_id = make_id()
  if has_fs() then pcall(love.filesystem.write, ID_FILE, distinct_id) end
  return distinct_id
end

local function scrub_props(props)
  local out = {}
  if type(props) ~= "table" then return out end
  for k, v in pairs(props) do
    local lk = tostring(k):lower()
    if not (lk:find("pass") or lk:find("token") or lk:find("secret") or lk:find("auth") or lk:find("apikey") or lk:find("cookie") or lk:find("email")) then
      if type(v) == "string" then out[tostring(k):sub(1, 48)] = v:sub(1, 120)
      elseif type(v) == "number" or type(v) == "boolean" then out[tostring(k):sub(1, 48)] = v end
    end
  end
  return out
end

local THREAD_POST = [[
  local chan_name, base_dir = ...
  local in_chan = love.thread.getChannel(chan_name)
  local lhttps = nil
  local ok_hl, hl = pcall(require, "src.core.https_loader")
  if ok_hl and hl and hl.load then lhttps = hl.load(base_dir) end
  if not lhttps then
    local ok_lh, m = pcall(require, "https")
    if ok_lh and m and m.request then lhttps = m end
  end
  local ok_ssl, https = pcall(require, "ssl.https")
  local ok_ltn, ltn12 = pcall(require, "ltn12")
  while true do
    local msg = in_chan:demand()
    if msg == "__QUIT__" then break end
    if type(msg) == "table" and msg.url and msg.body then
      if lhttps and lhttps.request then
        pcall(lhttps.request, msg.url, {
          method = "POST",
          headers = { ["Content-Type"] = "application/json" },
          data = msg.body,
          timeout = 6,
        })
      elseif ok_ssl and ok_ltn and https and https.request then
        if https.TIMEOUT ~= nil then https.TIMEOUT = 4 end
        pcall(https.request, {
          url = msg.url,
          method = "POST",
          headers = {
            ["Content-Type"] = "application/json",
            ["Content-Length"] = tostring(#msg.body),
          },
          source = ltn12.source.string(msg.body),
          protocol = "tlsv1_2",
          verify = "peer",
          options = "all",
        })
      end
    end
  end
]]

local WORKER_CHAN = "longlast_ph_worker_v1"
local ph_thread = nil
local ph_chan = nil
local ph_failed = false
local cached_ph_tls = nil

local function ph_has_tls()
  if cached_ph_tls ~= nil then return cached_ph_tls end
  cached_ph_tls = https_loader.has_tls()
  return cached_ph_tls
end

local function ensure_ph_worker()
  if ph_thread and ph_thread.isRunning and ph_thread:isRunning() and ph_chan then return true end
  if ph_failed then return false end
  local ok, ch = pcall(function()
    local c = love.thread.getChannel(WORKER_CHAN)
    local t = love.thread.newThread(THREAD_POST)
    t:start(WORKER_CHAN, https_loader.get_base_dir() or "")
    ph_thread = t
    return c
  end)
  if ok and ch then ph_chan = ch; return true end
  ph_failed = true
  return false
end

function M.shutdown()
  if ph_chan then
    pcall(function() ph_chan:push("__QUIT__") end)
  end
  ph_chan = nil
  ph_thread = nil
end

function M.capture(event_name, props)
  if not M.is_configured() then return false end
  if events_sent >= M.max_events then return false end
  local name = tostring(event_name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 64)
  if name == "" then return false end
  if not ph_has_tls() or type(love) ~= "table" or not love.thread then return false end
  events_sent = events_sent + 1

  local p = scrub_props(props)
  local os_name = (love.system and love.system.getOS and love.system.getOS()) or "unknown"
  p.app = "longlast"
  p.client = "love2d"
  p.os = tostring(os_name)
  p.app_version = M.app_version
  p["$process_person_profile"] = false

  local body = json.encode({
    api_key = tostring(M.api_key):gsub("^%s+", ""):gsub("%s+$", ""),
    event = name,
    distinct_id = M.get_distinct_id(),
    timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    properties = p,
  })
  local url = M.host:gsub("/+$", "") .. "/capture/"
  if not ensure_ph_worker() then return false end
  return pcall(function()
    ph_chan:push({ url = url, body = body })
  end)
end

function M.track_screen(screen_name)
  local s = tostring(screen_name or "")
  if s == "" or s == last_screen then return end
  last_screen = s
  M.capture("screen_viewed", { screen = s })
end

function M.init()
  if initialized then return M.is_configured() end
  initialized = true
  if not M.is_configured() then return false end
  M.get_distinct_id()
  M.capture("game_launched", { client = "love2d" })
  return true
end

return M
