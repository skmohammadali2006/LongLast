-- LongLast — Async Non-Blocking Supabase Auth & Cloud Save Sync Engine (LÖVE2D)
-- Runs HTTPS calls in a background love.thread so gameplay never drops frames.
-- Automatically detects TLS availability (lua-https / ssl.https) and falls back
-- gracefully to offline local-queue mode if TLS is unavailable in stock LÖVE 11.5.
local json = require("src.core.json")
local cfg = require("src.core.supabase_config")

local M = {}

local SESSION_FILE = "longlast_supabase_session_v1.json"
local GATE_FILE = "longlast_auth_gate_v1.json"
local DIRTY_FILE = "longlast_sync_dirty_v1.txt"
local LAST_SYNC_FILE = "longlast_last_sync_v1.txt"

local session = nil
local status = cfg.is_configured() and "signed_out" or "unconfigured"
local last_error = ""
local last_sync_at = nil
local dirty = false
local gate_done = false
local debounce_timer = nil
local pending_snapshot_fn = nil
local active_req = nil -- { kind, channel, callback }
local mem_store = {}

local function has_fs()
  return type(love) == "table" and love.filesystem ~= nil
end

local function write_file(name, data)
  if has_fs() then return love.filesystem.write(name, data) end
  mem_store[name] = data
  return true
end

local function read_file(name)
  if has_fs() then
    if not love.filesystem.getInfo(name) then return nil end
    return love.filesystem.read(name)
  end
  return mem_store[name]
end

local function remove_file(name)
  if has_fs() then
    if love.filesystem.getInfo(name) then love.filesystem.remove(name) end
  else
    mem_store[name] = nil
  end
end

function M.has_tls()
  if pcall(require, "https") then return true end
  if pcall(require, "ssl.https") then return true end
  return false
end

local function load_persisted()
  local raw = read_file(SESSION_FILE)
  if raw then
    local d = json.decode(raw)
    if type(d) == "table" and d.access_token and type(d.user) == "table" and d.user.id then
      session = d
    end
  end
  local g = read_file(GATE_FILE)
  if g then
    local dg = json.decode(g)
    if type(dg) == "table" and dg.done then gate_done = true end
  end
  dirty = (read_file(DIRTY_FILE) == "1")
  last_sync_at = read_file(LAST_SYNC_FILE)
  if not cfg.is_configured() then status = "unconfigured"
  elseif session then status = dirty and "pending" or "synced"
  else status = "signed_out" end
end

local function save_session(s)
  session = s
  if s then write_file(SESSION_FILE, json.encode(s))
  else remove_file(SESSION_FILE) end
end

function M.init()
  load_persisted()
end

function M.is_auth_gate_done()
  return gate_done or session ~= nil
end

function M.mark_auth_gate_done(mode)
  gate_done = true
  write_file(GATE_FILE, json.encode({ done = true, mode = mode or "guest", at = os.time() }))
end

function M.is_signed_in()
  return session ~= nil and session.access_token ~= nil and session.user ~= nil and session.user.id ~= nil
end

function M.get_session() return session end
function M.get_user() return session and session.user or nil end

function M.get_status()
  return {
    configured = cfg.is_configured(),
    tlsAvailable = M.has_tls(),
    signedIn = M.is_signed_in(),
    email = (session and session.user and session.user.email) or "",
    userId = (session and session.user and session.user.id) or "",
    status = status,
    dirty = dirty,
    lastError = last_error,
    lastSyncAt = last_sync_at,
  }
end

local function set_dirty(flag)
  dirty = flag and true or false
  if dirty then write_file(DIRTY_FILE, "1") else remove_file(DIRTY_FILE) end
end

local THREAD_HTTP = [[
  local req_json, chan_name = ...
  local out = love.thread.getChannel(chan_name)
  local ok_j, json = pcall(require, "src.core.json")
  if not ok_j then
    out:push('{"ok":false,"error":"JSON module unavailable in thread"}')
    return
  end
  local req = json.decode(req_json)
  local function respond(tbl) out:push(json.encode(tbl)) end

  -- 1. Prefer lua-https (LÖVE 12 / bundled lua-https)
  local ok_lh, lhttps = pcall(require, "https")
  if ok_lh and lhttps and lhttps.request then
    local opts = { method = req.method or "GET", headers = req.headers or {} }
    if req.body and #req.body > 0 then opts.data = req.body end
    local code, body = lhttps.request(req.url, opts)
    local ncode = tonumber(code) or 0
    respond({ ok = ncode >= 200 and ncode < 300, status = ncode, body = body or "" })
    return
  end

  -- 2. Fallback to LuaSec (ssl.https)
  local ok_ssl, https = pcall(require, "ssl.https")
  local ok_ltn, ltn12 = pcall(require, "ltn12")
  if ok_ssl and ok_ltn and https and https.request then
    if https.TIMEOUT ~= nil then https.TIMEOUT = req.timeout or 6 end
    local chunks = {}
    local hdrs = {}
    for k, v in pairs(req.headers or {}) do hdrs[k] = v end
    local src = nil
    if req.body and #req.body > 0 then
      hdrs["Content-Length"] = tostring(#req.body)
      src = ltn12.source.string(req.body)
    end
    local r, code = https.request({
      url = req.url,
      method = req.method or "GET",
      headers = hdrs,
      source = src,
      sink = ltn12.sink.table(chunks),
      protocol = "any",
      redirect = true,
    })
    local ncode = tonumber(code) or 0
    local body = table.concat(chunks)
    if r then
      respond({ ok = ncode >= 200 and ncode < 300, status = ncode, body = body })
    else
      respond({ ok = false, offline = true, status = 0, error = tostring(code or "Network error") })
    end
    return
  end

  respond({ ok = false, no_tls = true, status = 0, error = "HTTPS module unavailable in this LÖVE build. Progress saved locally." })
]]

local function start_request(kind, method, path, body_tbl, use_auth, extra_headers, cb)
  if not cfg.is_configured() then
    status = "unconfigured"
    if cb then cb({ ok = false, error = "Supabase not configured yet. Add URL & anon key in supabase_config.lua." }) end
    return false
  end
  if type(love) ~= "table" or not love.thread then
    if cb then cb({ ok = false, offline = true, error = "Threading unavailable." }) end
    return false
  end
  local headers = {
    apikey = cfg.anon_key,
    ["Content-Type"] = "application/json",
  }
  if use_auth and session and session.access_token then
    headers.Authorization = "Bearer " .. session.access_token
  end
  if extra_headers then
    for k, v in pairs(extra_headers) do headers[k] = v end
  end
  local req = {
    url = cfg.normalize_url() .. path,
    method = method,
    headers = headers,
    body = body_tbl ~= nil and json.encode(body_tbl) or nil,
    timeout = cfg.timeout_seconds or 6,
  }
  local chan_name = "longlast_sb_" .. tostring(math.random(100000, 999999))
  local ok, ch = pcall(function()
    local c = love.thread.getChannel(chan_name)
    local t = love.thread.newThread(THREAD_HTTP)
    t:start(json.encode(req), chan_name)
    return c
  end)
  if not ok or not ch then
    if cb then cb({ ok = false, offline = true, error = "Could not launch sync thread." }) end
    return false
  end
  active_req = { kind = kind, channel = ch, callback = cb }
  return true
end

function M.sign_up(email, password, username, cb)
  local em = tostring(email or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  local pw = tostring(password or "")
  local un = tostring(username or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #un == 0 then un = em:match("^([^@]+)") or "Forgemaster" end
  if not em:find("@") or #em < 5 then
    if cb then cb({ ok = false, error = "Enter a valid email address." }) end
    return false
  end
  if #pw < 6 then
    if cb then cb({ ok = false, error = "Password must be at least 6 characters." }) end
    return false
  end
  status = "syncing"
  return start_request("signup", "POST", "/auth/v1/signup", {
    email = em,
    password = pw,
    data = { username = un:sub(1, 18) },
  }, false, nil, function(res)
    if res.ok and res.data and res.data.access_token then
      save_session(res.data)
      M.mark_auth_gate_done("signed_in")
      status = "synced"; last_error = ""
      if cb then cb({ ok = true, session = session, needsConfirmation = false }) end
    elseif res.ok then
      status = "signed_out"; last_error = ""
      if cb then cb({ ok = true, needsConfirmation = true, message = "Account created! Confirm email, then sign in." }) end
    else
      status = "error"; last_error = res.error or "Sign up failed."
      if cb then cb({ ok = false, error = last_error }) end
    end
  end)
end

function M.sign_in(email, password, cb)
  local em = tostring(email or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  local pw = tostring(password or "")
  if not em:find("@") then
    if cb then cb({ ok = false, error = "Enter a valid email address." }) end
    return false
  end
  if #pw == 0 then
    if cb then cb({ ok = false, error = "Enter your password." }) end
    return false
  end
  status = "syncing"
  return start_request("signin", "POST", "/auth/v1/token?grant_type=password", {
    email = em,
    password = pw,
  }, false, nil, function(res)
    if res.ok and res.data and res.data.access_token then
      save_session(res.data)
      M.mark_auth_gate_done("signed_in")
      status = "synced"; last_error = ""
      if cb then cb({ ok = true, session = session }) end
    else
      status = "error"; last_error = res.error or "Invalid email or password."
      if cb then cb({ ok = false, error = last_error }) end
    end
  end)
end

function M.sign_out(cb)
  debounce_timer = nil
  pending_snapshot_fn = nil
  save_session(nil)
  set_dirty(false)
  status = cfg.is_configured() and "signed_out" or "unconfigured"
  last_error = ""
  if cb then cb({ ok = true }) end
end

function M.push_snapshot(snapshot, cb)
  if not M.is_signed_in() then
    set_dirty(true)
    if cb then cb({ ok = false, error = "Not signed in." }) end
    return false
  end
  local uid = session.user.id
  local payload = {
    user_id = uid,
    schema_version = 2,
    client_updated_at = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    meta = snapshot.meta or {},
    account_snapshot = snapshot.accountSnapshot or {},
    custom_heroes = snapshot.customHeroes or {},
    save_slots = snapshot.saveSlots or {},
    audio_prefs = snapshot.audioPrefs or {},
    bug_reports = snapshot.bugReports or {},
  }
  status = "syncing"
  return start_request("push_state", "POST", "/rest/v1/player_game_state?on_conflict=user_id", payload, true, {
    Prefer = "resolution=merge-duplicates,return=minimal",
  }, function(res)
    if res.ok then
      set_dirty(false)
      last_sync_at = os.date("!%Y-%m-%d %H:%M UTC")
      write_file(LAST_SYNC_FILE, last_sync_at)
      status = "synced"; last_error = ""
      -- Best-effort battle reports upload
      if type(snapshot.battleReports) == "table" and #snapshot.battleReports > 0 then
        local rows = {}
        for i = 1, math.min(60, #snapshot.battleReports) do
          local r = snapshot.battleReports[i]
          if type(r) == "table" and r.id then
            rows[#rows + 1] = {
              id = tostring(r.id),
              user_id = uid,
              wave = tonumber(r.wave) or 1,
              wave_name = tostring(r.waveName or ""),
              arena_id = tostring(r.arenaId or r.biomeId or ""),
              mode = tostring(r.mode or "campaign"),
              commander_id = tostring(r.commanderId or ""),
              outcome = tostring(r.outcome or "loss"),
              grade = tostring(r.grade or "B"),
              total_dmg = tonumber(r.totalDmg) or 0,
              total_heal = tonumber(r.totalHeal) or 0,
              squad_count = tonumber(r.squadCount) or 0,
              mvp_name = tostring(r.mvpName or ""),
              duration = tonumber(r.duration) or 0,
              payload = r,
            }
          end
        end
        if #rows > 0 then
          start_request("push_reports", "POST", "/rest/v1/battle_reports?on_conflict=user_id,id", rows, true, {
            Prefer = "resolution=merge-duplicates,return=minimal",
          }, nil)
        end
      end
      if cb then cb({ ok = true, syncedAt = last_sync_at }) end
    else
      set_dirty(true)
      status = "error"; last_error = res.error or "Sync failed."
      if cb then cb({ ok = false, error = last_error }) end
    end
  end)
end

function M.pull_snapshot(cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, error = "Not signed in." }) end
    return false
  end
  local uid = session.user.id
  status = "syncing"
  return start_request("pull_state", "GET", "/rest/v1/player_game_state?user_id=eq." .. uid .. "&select=*&limit=1", nil, true, nil, function(res)
    if not res.ok then
      status = "error"; last_error = res.error or "Restore failed."
      if cb then cb({ ok = false, error = last_error }) end
      return
    end
    local rows = type(res.data) == "table" and res.data or {}
    local row = rows[1]
    if not row then
      status = "synced"; last_error = ""
      if cb then cb({ ok = true, exists = false }) end
      return
    end
    -- Also pull battle reports
    start_request("pull_reports", "GET", "/rest/v1/battle_reports?user_id=eq." .. uid .. "&select=*&order=fought_at.desc&limit=60", nil, true, nil, function(rr)
      local rep_list = {}
      if rr.ok and type(rr.data) == "table" then
        for _, it in ipairs(rr.data) do
          rep_list[#rep_list + 1] = (type(it.payload) == "table" and it.payload.id) and it.payload or it
        end
      end
      last_sync_at = os.date("!%Y-%m-%d %H:%M UTC")
      write_file(LAST_SYNC_FILE, last_sync_at)
      status = "synced"; last_error = ""
      if cb then
        cb({
          ok = true,
          exists = true,
          snapshot = {
            meta = row.meta or {},
            accountSnapshot = row.account_snapshot or {},
            customHeroes = row.custom_heroes or {},
            saveSlots = row.save_slots or {},
            audioPrefs = row.audio_prefs or {},
            bugReports = row.bug_reports or {},
            battleReports = rep_list,
          },
        })
      end
    end)
  end)
end

function M.schedule_sync(snapshot_fn)
  if not cfg.is_configured() or not M.is_signed_in() then return end
  set_dirty(true)
  status = "pending"
  pending_snapshot_fn = snapshot_fn
  debounce_timer = cfg.sync_debounce_seconds or 2.0
end

function M.update(dt)
  if debounce_timer then
    debounce_timer = debounce_timer - dt
    if debounce_timer <= 0 and not active_req then
      debounce_timer = nil
      local fn = pending_snapshot_fn
      pending_snapshot_fn = nil
      if fn then
        local ok, snap = pcall(fn)
        if ok and snap then M.push_snapshot(snap, nil) end
      end
    end
  end

  if not active_req then return end
  local raw = active_req.channel:pop()
  if raw == nil then return end
  local req = active_req
  active_req = nil
  local parsed = json.decode(raw) or { ok = false, error = "Bad response" }
  if parsed.ok and type(parsed.body) == "string" and #parsed.body > 0 then
    parsed.data = json.decode(parsed.body)
  elseif not parsed.ok and not parsed.error then
    local err_tbl = (type(parsed.body) == "string" and #parsed.body > 0) and json.decode(parsed.body) or nil
    parsed.error = (type(err_tbl) == "table" and (err_tbl.msg or err_tbl.error_description or err_tbl.message or err_tbl.error)) or ("HTTP " .. tostring(parsed.status or 0))
  end
  if req.callback then pcall(req.callback, parsed) end
end

return M
