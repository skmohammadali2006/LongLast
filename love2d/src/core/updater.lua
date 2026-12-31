-- LongLast In-Game Auto-Update Checker (itch.io Wharf API)
-- Safe offline-first design:
--   * Runs asynchronously in a background love.thread with a 4-second timeout.
--   * Fails silently when offline, unconfigured, or if TLS (ssl.https) is unavailable.
--   * Never locks out paid or offline players.
local json = require("src.core.json")
local https_loader = require("src.core.https_loader")

local M = {}

local function detect_channel()
  local os_name = (type(love) == "table" and love.system and love.system.getOS and love.system.getOS()) or "Android"
  if os_name == "Windows" then return "windows"
  elseif os_name == "OS X" then return "macos"
  elseif os_name == "Linux" then return "linux" end
  return "android"
end

-- Update these before releasing on itch.io:
M.CURRENT_VERSION = "1.0.1"
M.ITCH_TARGET     = "" -- Set to "yourname/longlast" (must match your `butler push` target)
M.ITCH_CHANNEL    = detect_channel()
M.ITCH_GAME_URL   = "https://itch.io" -- Set to "https://yourname.itch.io/longlast"
M.TIMEOUT_SECONDS = 4

local check_started = false
local result_channel = nil
local dismissed_versions = {}
local pending_update = nil

local function parse_semver(v)
  if type(v) ~= "string" then return nil end
  local maj, min, pat = v:match("^%s*[vV]?(%d+)%.(%d+)%.?(%d*)")
  if not maj then return nil end
  return { tonumber(maj) or 0, tonumber(min) or 0, tonumber(pat) or 0 }
end

function M.compare_versions(a, b)
  local pa, pb = parse_semver(a), parse_semver(b)
  if not pa or not pb then return 0 end
  for i = 1, 3 do
    if pa[i] > pb[i] then return 1 end
    if pa[i] < pb[i] then return -1 end
  end
  return 0
end

function M.is_newer(latest, current)
  if type(latest) ~= "string" or latest == "" then return false end
  return M.compare_versions(latest, current or M.CURRENT_VERSION) > 0
end

function M.build_check_url(target, channel)
  local t = target or M.ITCH_TARGET
  local c = channel or M.ITCH_CHANNEL
  if type(t) ~= "string" or t == "" or t:find("YOUR_") then return nil end
  return "https://api.itch.io/wharf/latest?target=" .. t .. "&channel_name=" .. c
end

function M.parse_latest(body)
  if type(body) ~= "string" or body == "" then return nil end
  local decoded = json.decode(body)
  if type(decoded) == "table" and type(decoded.latest) == "string" and decoded.latest ~= "" then
    return decoded.latest
  end
  return body:match('"latest"%s*:%s*"([^"]+)"')
end

local THREAD_CODE = [[
  local url, timeout, chan_name, base_dir = ...
  local out = love.thread.getChannel(chan_name)
  local ok, res = pcall(function()
    local lhttps = nil
    local ok_hl, hl = pcall(require, "src.core.https_loader")
    if ok_hl and hl and hl.load then lhttps = hl.load(base_dir) end
    if not lhttps then
      local ok_lh, m = pcall(require, "https")
      if ok_lh and m and m.request then lhttps = m end
    end
    if lhttps and lhttps.request then
      local code, body = lhttps.request(url, { method = "GET", timeout = timeout })
      if tonumber(code) == 200 and type(body) == "string" then
        return body
      end
      return nil
    end
    local ok_ssl, https = pcall(require, "ssl.https")
    local ok_ltn, ltn12 = pcall(require, "ltn12")
    if ok_ssl and ok_ltn and https and https.request then
      if https.TIMEOUT ~= nil then https.TIMEOUT = timeout end
      local chunks = {}
      local r, code = https.request({
        url = url,
        method = "GET",
        sink = ltn12.sink.table(chunks),
        protocol = "any",
        redirect = true,
      })
      if r and tonumber(code) == 200 then
        return table.concat(chunks)
      end
      return nil
    end
    local ok_http, http = pcall(require, "socket.http")
    if ok_http and http and http.request and url:match("^http://") then
      http.TIMEOUT = timeout
      local body, code = http.request(url)
      if body and tonumber(code) == 200 then return body end
    end
    return nil
  end)
  out:push(ok and (res or "") or "")
]]

function M.start_check(opts)
  if check_started then return false end
  opts = opts or {}
  local url = opts.url or M.build_check_url(opts.target, opts.channel)
  if not url then return false end
  if type(love) ~= "table" or not love.thread then return false end

  check_started = true
  local chan_name = "longlast_update_check"
  local ok, th = pcall(function()
    result_channel = love.thread.getChannel(chan_name)
    local t = love.thread.newThread(THREAD_CODE)
    t:start(url, opts.timeout or M.TIMEOUT_SECONDS, chan_name, https_loader.get_base_dir() or "")
    return t
  end)
  if not ok or not th then
    result_channel = nil
    return false
  end
  return true
end

function M.poll()
  if pending_update then return pending_update end
  if not result_channel then return nil end
  local raw = result_channel:pop()
  if raw == nil then return nil end
  result_channel = nil
  if raw == "" then return nil end

  local latest = M.parse_latest(raw)
  if latest and M.is_newer(latest, M.CURRENT_VERSION) and not dismissed_versions[latest] then
    pending_update = {
      current = M.CURRENT_VERSION,
      latest = latest,
      url = M.ITCH_GAME_URL,
    }
    return pending_update
  end
  return nil
end

function M.dismiss(version)
  if version then dismissed_versions[version] = true end
  pending_update = nil
end

function M.open_download_page(url)
  local target = url or M.ITCH_GAME_URL
  if type(love) == "table" and love.system and love.system.openURL then
    pcall(love.system.openURL, target)
    return true
  end
  return false
end

function M.reset_for_test()
  check_started = false
  result_channel = nil
  pending_update = nil
  dismissed_versions = {}
end

return M
