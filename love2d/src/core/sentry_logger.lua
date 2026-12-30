-- LongLast — Lightweight Async Sentry Error Reporter (Envelope API, LÖVE2D)
-- Public write-only DSN (safe for client APK bundles). Zero PII, rate-limited.
-- Queues offline/no-TLS errors safely to disk instead of crashing.
local json = require("src.core.json")

local M = {}

M.DSN = "https://a826a61ba6d4430b16f77f23d0f5f473@o4512690291671040.ingest.de.sentry.io/4512690344099920"
M.RELEASE = "longlast@1.0.0"
M.ENVIRONMENT = "production"

local QUEUE_FILE = "longlast_sentry_queue_v1.json"
local MAX_EVENTS = 10
local MAX_BREADCRUMBS = 20
local events_sent = 0
local breadcrumbs = {}
local last_key = ""
local last_time = 0
local endpoint = nil
local mem_queue = {}

local function has_fs() return type(love) == "table" and love.filesystem ~= nil end

function M.parse_dsn(dsn)
  local s = tostring(dsn or M.DSN):gsub("^%s+", ""):gsub("%s+$", "")
  local key, host, proj = s:match("^https://([^@]+)@([^/]+)/(.+)$")
  if not key or not host or not proj then return nil end
  proj = proj:gsub("/+$", "")
  return {
    dsn = s,
    key = key,
    host = host,
    project_id = proj,
    envelope_url = "https://" .. host .. "/api/" .. proj .. "/envelope/?sentry_key=" .. key .. "&sentry_version=7",
  }
end

local function make_event_id()
  local chars = "0123456789abcdef"
  local out = {}
  math.randomseed((os.time() or 0) + math.floor((os.clock() or 0) * 100000))
  for i = 1, 32 do
    local idx = math.random(1, 16)
    out[i] = chars:sub(idx, idx)
  end
  return table.concat(out)
end

local function load_queue()
  if has_fs() and love.filesystem.getInfo(QUEUE_FILE) then
    local raw = love.filesystem.read(QUEUE_FILE)
    local d = raw and json.decode(raw)
    if type(d) == "table" then mem_queue = d; return d end
  end
  return mem_queue
end

local function save_queue(q)
  mem_queue = q
  while #mem_queue > 15 do table.remove(mem_queue, 1) end
  if has_fs() then pcall(love.filesystem.write, QUEUE_FILE, json.encode(mem_queue)) end
end

local THREAD_SEND = [[
  local url, body = ...
  local lhttps = nil
  local ok_lh, m = pcall(require, "https")
  if ok_lh and m and m.request then lhttps = m end
  if not lhttps then
    local ok_dl, fn = pcall(package.loadlib, "libhttps.so", "luaopen_https")
    if ok_dl and type(fn) == "function" then
      local ok_m, mod = pcall(fn)
      if ok_m and mod and mod.request then lhttps = mod end
    end
  end
  if lhttps and lhttps.request then
    pcall(lhttps.request, url, {
      method = "POST",
      headers = { ["Content-Type"] = "application/x-sentry-envelope" },
      data = body,
      timeout = 6,
    })
    return
  end
  local ok_ssl, https = pcall(require, "ssl.https")
  local ok_ltn, ltn12 = pcall(require, "ltn12")
  if ok_ssl and ok_ltn and https and https.request then
    if https.TIMEOUT ~= nil then https.TIMEOUT = 4 end
    pcall(https.request, {
      url = url,
      method = "POST",
      headers = {
        ["Content-Type"] = "application/x-sentry-envelope",
        ["Content-Length"] = tostring(#body),
      },
      source = ltn12.source.string(body),
      protocol = "tlsv1_2",
      verify = "peer",
      options = "all",
    })
  end
]]

local cached_s_tls = nil
local function s_has_tls()
  if cached_s_tls ~= nil then return cached_s_tls end
  cached_s_tls = (pcall(require, "https") or pcall(package.loadlib, "libhttps.so", "luaopen_https") or pcall(require, "ssl.https")) and true or false
  return cached_s_tls
end

local function send_envelope(event)
  if not endpoint then endpoint = M.parse_dsn(M.DSN) end
  if not endpoint then return false end
  local msg = tostring(event.message or "")
  local now = os.time()
  if events_sent >= MAX_EVENTS then return false end
  if msg == last_key and (now - last_time) < 3 then return false end
  last_key = msg; last_time = now
  events_sent = events_sent + 1

  local eid = make_event_id()
  local header = json.encode({
    event_id = eid,
    sent_at = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    dsn = endpoint.dsn,
    sdk = { name = "longlast.lua.envelope", version = "1.0.0" },
  })
  local item = json.encode({ type = "event", content_type = "application/json" })
  event.event_id = eid
  local body = header .. "\n" .. item .. "\n" .. json.encode(event)

  if s_has_tls() and type(love) == "table" and love.thread then
    local ok = pcall(function()
      local t = love.thread.newThread(THREAD_SEND)
      t:start(endpoint.envelope_url, body)
    end)
    if ok then return true end
  end
  -- Offline / no-TLS fallback: store safely in bounded queue
  local q = load_queue()
  q[#q + 1] = { at = now, message = msg:sub(1, 200), level = event.level or "error" }
  save_queue(q)
  return false
end

function M.init(opts)
  opts = opts or {}
  if opts.environment then M.ENVIRONMENT = tostring(opts.environment) end
  endpoint = M.parse_dsn(opts.dsn or M.DSN)
  M.breadcrumb("lifecycle", "Sentry initialized", "info")
  return endpoint ~= nil
end

function M.breadcrumb(category, message, level)
  breadcrumbs[#breadcrumbs + 1] = {
    timestamp = os.time(),
    category = tostring(category or "app"):sub(1, 40),
    message = tostring(message or ""):sub(1, 200),
    level = level or "info",
  }
  while #breadcrumbs > MAX_BREADCRUMBS do table.remove(breadcrumbs, 1) end
end

function M.capture_error(err, extra)
  local os_name = (type(love) == "table" and love.system and love.system.getOS and love.system.getOS()) or "unknown"
  local msg = tostring(err or "Lua error"):sub(1, 500)
  return send_envelope({
    timestamp = os.time(),
    platform = "other",
    level = "error",
    release = M.RELEASE,
    environment = M.ENVIRONMENT,
    message = msg,
    tags = { app = "longlast", client = "love2d", os = tostring(os_name) },
    breadcrumbs = { values = breadcrumbs },
    extra = type(extra) == "table" and extra or nil,
    exception = {
      values = { { type = "LuaError", value = msg } },
    },
  })
end

function M.capture_message(msg, level)
  local os_name = (type(love) == "table" and love.system and love.system.getOS and love.system.getOS()) or "unknown"
  return send_envelope({
    timestamp = os.time(),
    platform = "other",
    level = level or "info",
    release = M.RELEASE,
    environment = M.ENVIRONMENT,
    message = tostring(msg or ""):sub(1, 500),
    tags = { app = "longlast", client = "love2d", os = tostring(os_name) },
    breadcrumbs = { values = breadcrumbs },
  })
end

function M.get_queue_count()
  return #load_queue()
end

return M
