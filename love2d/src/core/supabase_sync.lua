-- LongLast — Hardened Async Supabase Auth & Full Cloud Sync Engine (LÖVE2D)
-- Fixes:
--   * Blocks service_role / sb_secret_ keys at runtime
--   * Strict UUID validation before PostgREST query interpolation
--   * Proper FIFO request queue (no clobbered/orphaned callbacks on concurrent calls!)
--   * Automatic access token refresh (on expiry & HTTP 401 retry)
--   * Upserts public.profiles + player_game_state + battle_reports
--   * Server-side sign-out (/auth/v1/logout) + reset_password (/auth/v1/recover)
--   * TLS 1.2+ preference (no SSLv3/TLS1.0 downgrade!)
--   * Per-user dirty flag & last_sync_at isolation
--   * Checks ALL 3 pull endpoints so errors never wipe local reports
local json = require("src.core.json")
local cfg = require("src.core.supabase_config")
local https_loader = require("src.core.https_loader")

local M = {}

local SESSION_FILE = "longlast_supabase_session_v1.json"
local GATE_FILE = "longlast_auth_gate_v1.json"
local DIRTY_FILE = "longlast_sync_dirty_v1.json"
local LAST_SYNC_FILE = "longlast_last_sync_v1.json"
local OWNER_FILE = "longlast_data_owner_v1.txt"
local WALLET_BASELINE_FILE = "longlast_wallet_baseline_v1.json"

local session = nil
local session_epoch = 0
local status = cfg.is_configured() and "signed_out" or "unconfigured"
local last_error = ""
local last_sync_at = nil
local dirty = false
local gate_done = false
local debounce_timer = nil
local retry_timer = 10.0
local pending_snapshot_fn = nil
local cached_has_tls = nil
local active_req = nil
local req_queue = {}
local worker_thread = nil
local worker_req_chan = nil
local worker_failed = false
local refreshing = false
local refresh_waiters = {}
local mem_store = {}
local req_seq = 0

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

function M.is_valid_uuid(id)
  if type(id) ~= "string" then return false end
  return id:match("^[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]%-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]%-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]%-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]%-[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]$") ~= nil
end

local function sanitize_text(s, max_len, fallback)
  local clean = tostring(s or ""):gsub("[%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
  if #clean == 0 then return fallback or "" end
  return clean:sub(1, max_len or 48)
end

local function minimal_session(raw)
  if type(raw) ~= "table" or type(raw.access_token) ~= "string" or raw.access_token == "" then return nil end
  if type(raw.user) ~= "table" or not M.is_valid_uuid(raw.user.id) then return nil end
  local now = os.time()
  local exp = tonumber(raw.expires_at)
  if not exp or exp <= 0 then exp = now + (tonumber(raw.expires_in) or 3600) end
  return {
    access_token = raw.access_token,
    refresh_token = type(raw.refresh_token) == "string" and raw.refresh_token or "",
    expires_at = exp,
    user = {
      id = raw.user.id,
      email = type(raw.user.email) == "string" and raw.user.email or "",
    },
  }
end

local function load_native_https()
  return https_loader.load()
end

function M.has_tls()
  if cached_has_tls ~= nil then return cached_has_tls end
  cached_has_tls = https_loader.has_tls()
  return cached_has_tls
end

local function format_cfg_error()
  local issue = cfg.get_config_issue()
  if issue == "secret_key_blocked" then return "SECURITY BLOCK: Never use service_role / sb_secret_ key in client!" end
  if issue == "invalid_url" then return "Invalid Supabase URL (must start with https://)." end
  if issue == "invalid_key" then return "Invalid Supabase anon/publishable key." end
  return "Supabase not configured yet. Add URL & anon key in supabase_config.lua."
end

local function set_dirty(flag, user_id)
  dirty = flag and true or false
  if dirty then
    write_file(DIRTY_FILE, json.encode({ dirty = true, userId = tostring(user_id or (session and session.user and session.user.id) or ""), at = os.time() }))
  else
    remove_file(DIRTY_FILE)
  end
end

local function load_persisted()
  local raw = read_file(SESSION_FILE)
  if raw then session = minimal_session(json.decode(raw)) end
  local g = read_file(GATE_FILE)
  if g then
    local dg = json.decode(g)
    if type(dg) == "table" and dg.done then gate_done = true end
  end
  local d_raw = read_file(DIRTY_FILE)
  if d_raw then
    local dd = json.decode(d_raw)
    if type(dd) == "table" and dd.dirty then
      if not dd.userId or dd.userId == "" or (session and dd.userId == session.user.id) then
        dirty = true
      end
    end
  end
  local ls_raw = read_file(LAST_SYNC_FILE)
  if ls_raw then
    local ld = json.decode(ls_raw)
    if type(ld) == "table" and (not ld.userId or (session and ld.userId == session.user.id)) then
      last_sync_at = ld.at
    end
  end
  if not cfg.is_configured() then status = "unconfigured"
  elseif session then status = dirty and "pending" or "synced"
  else status = "signed_out" end
end

local function save_session(s)
  session = minimal_session(s)
  if session then write_file(SESSION_FILE, json.encode(session))
  else remove_file(SESSION_FILE) end
end

function M.init()
  load_persisted()
end

function M.get_data_owner()
  local o = read_file(OWNER_FILE)
  return (o and #o > 0) and o or "guest"
end

function M.set_data_owner(owner)
  write_file(OWNER_FILE, tostring(owner or "guest"))
end

function M.can_migrate_local_to(uid)
  local o = M.get_data_owner()
  return o == "" or o == "guest" or o == uid
end

function M.clear_cloud_local_cache()
  remove_file("fateforge_meta_v2.json")
  remove_file("fateforge_battle_reports_v2.json")
  remove_file("fateforge_custom_heroes_v1.json")
  remove_file("fateforge_bug_reports_v1.json")
  for s = 1, 3 do
    remove_file("fateforge_slot_" .. s .. "_v2.json")
    remove_file("fateforge_slot_" .. s .. "_v2.bak.json")
  end
  M.set_data_owner("guest")
end

function M.is_auth_gate_done() return gate_done or session ~= nil end

function M.mark_auth_gate_done(mode)
  gate_done = true
  write_file(GATE_FILE, json.encode({ done = true, mode = mode or "guest", at = os.time() }))
end

function M.is_signed_in()
  return session ~= nil and session.access_token ~= nil and session.user ~= nil and M.is_valid_uuid(session.user.id)
end

function M.is_busy() return active_req ~= nil or #req_queue > 0 or refreshing end
function M.is_dirty() return dirty == true end
function M.get_queue_len() return #req_queue + (active_req and 1 or 0) end
function M.get_session() return session end
function M.get_user() return session and session.user or nil end

function M.get_status()
  return {
    configured = cfg.is_configured(),
    configIssue = cfg.get_config_issue(),
    tlsAvailable = M.has_tls(),
    signedIn = M.is_signed_in(),
    busy = M.is_busy(),
    email = (session and session.user and session.user.email) or "",
    userId = (session and session.user and session.user.id) or "",
    status = status,
    dirty = dirty,
    lastError = last_error,
    lastSyncAt = last_sync_at,
  }
end

local THREAD_WORKER = [[
  local in_chan_name, base_dir = ...
  local in_chan = love.thread.getChannel(in_chan_name)
  local ok_j, json = pcall(require, "src.core.json")

  -- Load native lua-https (Windows https.dll / Android libhttps.so / LOVE 12) ONCE per worker thread
  local lhttps = nil
  do
    local ok_hl, hl = pcall(require, "src.core.https_loader")
    if ok_hl and hl and hl.load then lhttps = hl.load(base_dir) end
    if not lhttps then
      local ok_lh, m = pcall(require, "https")
      if ok_lh and m and m.request then lhttps = m end
    end
  end

  local function do_one(req)
    if lhttps and lhttps.request then
      local opts = { method = req.method or "GET", headers = req.headers or {}, timeout = req.timeout or 10 }
      if req.body and #req.body > 0 then opts.data = req.body end
      local ok_call, code, body = pcall(lhttps.request, req.url, opts)
      if not ok_call then
        return { ok = false, offline = true, status = 0, error = tostring(code or "HTTPS error") }
      end
      local ncode = tonumber(code) or 0
      if ncode == 0 then
        return { ok = false, offline = true, status = 0, error = tostring(body or "Network error") }
      end
      return { ok = ncode >= 200 and ncode < 300, status = ncode, body = body or "" }
    end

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
      local ok_call, r, code = pcall(https.request, {
        url = req.url,
        method = req.method or "GET",
        headers = hdrs,
        source = src,
        sink = ltn12.sink.table(chunks),
        protocol = "tlsv1_2",
        verify = "peer",
        options = "all",
        redirect = true,
      })
      if not ok_call then
        return { ok = false, offline = true, status = 0, error = tostring(r or "TLS error") }
      end
      local ncode = tonumber(code) or 0
      local body = table.concat(chunks)
      if r then
        return { ok = ncode >= 200 and ncode < 300, status = ncode, body = body }
      end
      return { ok = false, offline = true, status = 0, error = tostring(code or "Network error") }
    end

    return { ok = false, no_tls = true, status = 0, error = "HTTPS module unavailable in this LÖVE build. Progress saved locally." }
  end

  while true do
    local msg = in_chan:demand()
    if msg == "__QUIT__" then break end
    if type(msg) == "table" and msg.chan and msg.json then
      local out = love.thread.getChannel(msg.chan)
      if not ok_j then
        out:push('{"ok":false,"error":"JSON module unavailable in thread"}')
      else
        local ok_d, req = pcall(json.decode, msg.json)
        if not ok_d or type(req) ~= "table" then
          out:push('{"ok":false,"error":"Invalid request payload"}')
        else
          local ok_r, res = pcall(do_one, req)
          if not ok_r then
            out:push('{"ok":false,"offline":true,"status":0,"error":"Worker error"}')
          else
            local ok_e, enc = pcall(json.encode, res)
            out:push(ok_e and enc or '{"ok":false,"error":"Response encode error"}')
          end
        end
      end
    end
  end
]]

local WORKER_CHAN_NAME = "longlast_sb_worker_in_v1"

local function ensure_worker()
  if worker_thread and worker_thread.isRunning and worker_thread:isRunning() and worker_req_chan then
    return true
  end
  if worker_failed then return false end
  local ok, ch = pcall(function()
    local c = love.thread.getChannel(WORKER_CHAN_NAME)
    local t = love.thread.newThread(THREAD_WORKER)
    t:start(WORKER_CHAN_NAME, https_loader.get_base_dir() or "")
    worker_thread = t
    return c
  end)
  if ok and ch then
    worker_req_chan = ch
    return true
  end
  worker_failed = true
  return false
end

function M.shutdown()
  if worker_req_chan then
    pcall(function() worker_req_chan:push("__QUIT__") end)
  end
  worker_req_chan = nil
  worker_thread = nil
end

local function launch_next()
  if active_req or #req_queue == 0 then return end
  local item = table.remove(req_queue, 1)
  if item.use_auth and session and session.access_token then
    item.headers.Authorization = "Bearer " .. session.access_token
  end
  req_seq = req_seq + 1
  local chan_name = "longlast_sb_" .. tostring(os.time()) .. "_" .. tostring(req_seq)
  local body_json = nil
  if item.body_tbl ~= nil then
    local ok_b, bj = pcall(json.encode, item.body_tbl)
    if not ok_b then
      if item.callback then pcall(item.callback, { ok = false, error = "Snapshot encode failed." }) end
      launch_next()
      return
    end
    body_json = bj
  end
  local req = {
    url = cfg.normalize_url() .. item.path,
    method = item.method,
    headers = item.headers,
    body = body_json,
    timeout = cfg.timeout_seconds or 6,
  }
  local ok_req, req_json = pcall(json.encode, req)
  if not ok_req then
    if item.callback then pcall(item.callback, { ok = false, error = "Request encode failed." }) end
    launch_next()
    return
  end
  if not ensure_worker() then
    if item.callback then pcall(item.callback, { ok = false, offline = true, error = "Could not launch sync thread." }) end
    launch_next()
    return
  end
  local ok, ch = pcall(function()
    local c = love.thread.getChannel(chan_name)
    worker_req_chan:push({ chan = chan_name, json = req_json })
    return c
  end)
  if not ok or not ch then
    if item.callback then pcall(item.callback, { ok = false, offline = true, error = "Could not queue sync request." }) end
    launch_next()
    return
  end
  item.channel = ch
  active_req = item
end

local function enqueue_request(kind, method, path, body_tbl, use_auth, extra_headers, cb, allow_retry)
  if not cfg.is_configured() then
    status = "unconfigured"
    if cb then cb({ ok = false, error = format_cfg_error() }) end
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
  if extra_headers then
    for k, v in pairs(extra_headers) do headers[k] = v end
  end
  req_queue[#req_queue + 1] = {
    kind = kind, method = method, path = path, body_tbl = body_tbl,
    use_auth = use_auth and true or false, headers = headers,
    callback = cb, allow_retry = allow_retry ~= false, epoch = session_epoch,
  }
  launch_next()
  return true
end

-- Read-only public configuration endpoint. Uses the same isolated TLS request worker,
-- but never attaches a player session token to the request.
function M.get_public_game_config(cb)
  return enqueue_request(
    "public_game_config",
    "GET",
    "/functions/v1/habar-public-config",
    nil,
    false,
    { Accept = "application/json" },
    cb,
    false
  )
end

function M.refresh_session(cb)
  if not session or not session.refresh_token or session.refresh_token == "" then
    if cb then cb({ ok = false, error = "No refresh token." }) end
    return false
  end
  if cb then refresh_waiters[#refresh_waiters + 1] = cb end
  if refreshing then return true end
  refreshing = true
  return enqueue_request("refresh", "POST", "/auth/v1/token?grant_type=refresh_token", {
    refresh_token = session.refresh_token,
  }, false, nil, function(res)
    refreshing = false
    local waiters = refresh_waiters
    refresh_waiters = {}
    local ok = false
    if res.ok and res.data and res.data.access_token then
      save_session(res.data)
      ok = true
    elseif res.status == 400 or res.status == 401 then
      save_session(nil)
      status = "signed_out"
    end
    for _, fn in ipairs(waiters) do
      pcall(fn, ok and { ok = true, session = session } or { ok = false, error = res.error or "Session expired." })
    end
  end, false)
end

local function authed_request(kind, method, path, body_tbl, extra_headers, cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, status = 401, error = "Not signed in." }) end
    return false
  end
  local function dispatch(can_retry)
    enqueue_request(kind, method, path, body_tbl, true, extra_headers, function(res)
      if res.status == 401 and can_retry and session and session.refresh_token ~= "" then
        M.refresh_session(function(rr)
          if rr.ok then dispatch(false)
          elseif cb then cb({ ok = false, status = 401, error = "Session expired. Please sign in again." }) end
        end)
        return
      end
      if cb then cb(res) end
    end, false)
  end
  if session.expires_at and os.time() >= (session.expires_at - 90) then
    return M.refresh_session(function(rr)
      if rr.ok then dispatch(false)
      elseif cb then cb({ ok = false, status = 401, error = "Session expired. Please sign in again." }) end
    end)
  end
  dispatch(true)
  return true
end
local function read_wallet_baseline(uid)
  local raw = read_file(WALLET_BASELINE_FILE)
  local saved = raw and json.decode(raw) or nil
  if type(saved) ~= "table" or saved.userId ~= uid then return nil end
  local emb, gems, coins = tonumber(saved.embers), tonumber(saved.bankedGems), tonumber(saved.bankedCoins)
  if not emb or not gems or not coins then return nil end
  return { embers = emb, bankedGems = gems, bankedCoins = coins }
end

local function save_wallet_baseline(uid, wallet)
  if not uid or type(wallet) ~= "table" then return end
  write_file(WALLET_BASELINE_FILE, json.encode({
    userId = tostring(uid),
    embers = tonumber(wallet.embers) or 0,
    bankedGems = tonumber(wallet.bankedGems) or 0,
    bankedCoins = tonumber(wallet.bankedCoins) or 0,
    at = os.time(),
  }))
end

local function new_request_uuid()
  local seed = tostring(os.time()) .. tostring(math.floor((os.clock() or 0) * 1000000)) .. tostring(math.random(100000, 999999))
  local h = 0
  for i = 1, #seed do h = (h * 33 + seed:byte(i)) % 4294967296 end
  local a = string.format("%08x", h)
  local b = string.format("%04x", math.random(0, 65535))
  local c = string.format("4%03x", math.random(0, 4095))
  local d = string.format("%x%03x", math.random(8, 11), math.random(0, 4095))
  local e = string.format("%04x%04x%04x", math.random(0, 65535), math.random(0, 65535), math.random(0, 65535))
  return a .. "-" .. b .. "-" .. c .. "-" .. d .. "-" .. e
end

function M.create_tebex_checkout(product_id, cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, status = 401, error = "Sign in to your LongLast account before purchasing." }) end
    return false
  end
  local pid = tostring(product_id or "")
  if not pid:match("^[%w_]+$") or #pid < 3 or #pid > 64 then
    if cb then cb({ ok = false, error = "Invalid store package." }) end
    return false
  end
  return authed_request("tebex_checkout", "POST", "/functions/v1/tebex-create-checkout", {
    product_id = pid,
    request_id = new_request_uuid(),
  }, nil, function(res)
    if not res.ok then
      if cb then cb({ ok = false, error = res.error or "Could not create Tebex checkout." }) end
      return
    end
    local data = res.data
    local url = type(data) == "table" and tostring(data.checkout_url or "") or ""
    local order_id = type(data) == "table" and tostring(data.order_id or "") or ""
    local safe_url = url:match("^https://checkout%.tebex%.io/") or url:match("^https://pay%.tebex%.io/")
    if not safe_url or not M.is_valid_uuid(order_id) then
      if cb then cb({ ok = false, error = "Tebex returned an invalid checkout session." }) end
      return
    end
    if cb then cb({ ok = true, checkout_url = url, order_id = order_id }) end
  end)
end

function M.get_tebex_order_status(order_id, cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, status = 401, error = "Sign in again to check your order." }) end
    return false
  end
  local oid = tostring(order_id or "")
  if not M.is_valid_uuid(oid) then
    if cb then cb({ ok = false, error = "Invalid order reference." }) end
    return false
  end
  local path = "/rest/v1/tebex_orders?id=eq." .. oid ..
    "&select=id,status,product_name,expected_amount,expected_currency,embers_delta,gems_delta,coins_delta,created_at,paid_at,fulfilled_at&limit=1"
  return authed_request("tebex_order_status", "GET", path, nil, nil, function(res)
    if not res.ok then
      if cb then cb({ ok = false, error = res.error or "Could not check the order status." }) end
      return
    end
    local row = type(res.data) == "table" and res.data[1] or nil
    if not row then
      if cb then cb({ ok = false, error = "Order not found for this account." }) end
      return
    end
    if cb then cb({ ok = true, order = row }) end
  end)
end


function M.sign_up(email, password, username, cb)
  local em = tostring(email or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  local pw = tostring(password or "")
  local un = sanitize_text(username, 18, em:match("^([^@]+)") or "Forgemaster")
  if not em:match("^[^%s@]+@[^%s@]+%.[^%s@]+$") then
    if cb then cb({ ok = false, error = "Enter a valid email address." }) end
    return false
  end
  if #pw < 6 or #pw > 128 then
    if cb then cb({ ok = false, error = "Password must be 6-128 characters." }) end
    return false
  end
  status = "syncing"
  return enqueue_request("signup", "POST", "/auth/v1/signup", {
    email = em, password = pw, data = { username = un },
  }, false, nil, function(res)
    if res.ok and res.data and res.data.access_token then
      local saved = minimal_session(res.data)
      if not saved then status = "error"; last_error = "Invalid session"; if cb then cb({ ok = false, error = last_error }) end; return end
      if not M.can_migrate_local_to(saved.user.id) then M.clear_cloud_local_cache() end
      session_epoch = session_epoch + 1
      set_dirty(false)
      save_session(saved)
      M.set_data_owner(saved.user.id)
      M.mark_auth_gate_done("signed_in")
      last_sync_at = nil; status = "synced"; last_error = ""
      if cb then cb({ ok = true, session = session, needsConfirmation = false }) end
    elseif res.ok then
      status = "signed_out"; last_error = ""
      if cb then cb({ ok = true, needsConfirmation = true, message = "Account created! Confirm email, then sign in." }) end
    else
      status = "error"; last_error = res.error or "Sign up failed."
      if cb then cb({ ok = false, error = last_error }) end
    end
  end, false)
end

function M.sign_in(email, password, cb)
  local em = tostring(email or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  local pw = tostring(password or "")
  if not em:match("^[^%s@]+@[^%s@]+%.[^%s@]+$") then
    if cb then cb({ ok = false, error = "Enter a valid email address." }) end
    return false
  end
  if #pw == 0 or #pw > 128 then
    if cb then cb({ ok = false, error = "Enter your password." }) end
    return false
  end
  status = "syncing"
  return enqueue_request("signin", "POST", "/auth/v1/token?grant_type=password", {
    email = em, password = pw,
  }, false, nil, function(res)
    if res.ok and res.data and res.data.access_token then
      local saved = minimal_session(res.data)
      if not saved then status = "error"; last_error = "Invalid session"; if cb then cb({ ok = false, error = last_error }) end; return end
      if not session or session.user.id ~= saved.user.id then
        if not M.can_migrate_local_to(saved.user.id) then M.clear_cloud_local_cache() end
        set_dirty(false)
        last_sync_at = nil
      end
      session_epoch = session_epoch + 1
      save_session(saved)
      M.set_data_owner(saved.user.id)
      M.mark_auth_gate_done("signed_in")
      status = "synced"; last_error = ""
      if cb then cb({ ok = true, session = session }) end
    else
      status = "error"; last_error = res.error or "Invalid email or password."
      if cb then cb({ ok = false, error = last_error }) end
    end
  end, false)
end

function M.reset_password(email, cb)
  local em = tostring(email or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
  if not em:match("^[^%s@]+@[^%s@]+%.[^%s@]+$") then
    if cb then cb({ ok = false, error = "Enter a valid email address first." }) end
    return false
  end
  return enqueue_request("recover", "POST", "/auth/v1/recover", { email = em }, false, nil, function(res)
    if cb then cb(res.ok and { ok = true } or { ok = false, error = res.error or "Reset request failed." }) end
  end, false)
end

function M.sign_out(cb, opts)
  debounce_timer = nil
  pending_snapshot_fn = nil
  req_queue = {}
  local old_tok = session and session.access_token or nil
  session_epoch = session_epoch + 1
  if old_tok and cfg.is_configured() then
    -- Send logout with captured token without retaining session locally (strict FIFO after any active request)
    enqueue_request("logout", "POST", "/auth/v1/logout", {}, false, { Authorization = "Bearer " .. old_tok }, nil, false)
  end
  save_session(nil)
  set_dirty(false)
  last_sync_at = nil
  remove_file(LAST_SYNC_FILE)
  if opts and opts.clear_local then M.clear_cloud_local_cache()
  else M.set_data_owner("guest") end
  status = cfg.is_configured() and "signed_out" or "unconfigured"
  last_error = ""
  if cb then cb({ ok = true }) end
end

function M.submit_deletion_request(reason, details, username, cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, error = "Please sign in first." }) end
    return false
  end
  local uid = session.user.id
  local allowed = { privacy = true, switching_account = true, taking_break = true, bugs = true, other = true }
  local r_key = tostring(reason or "other"):lower()
  if not allowed[r_key] then r_key = "other" end
  local det = tostring(details or ""):gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 1000)
  local un = sanitize_text(username, 48, "Forgemaster")
  local rid = "del_" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
  local row = {
    id = rid,
    user_id = uid,
    email = tostring(session.user.email or ""):sub(1, 120),
    username = un,
    reason = r_key,
    details = det,
    status = "pending",
  }
  return authed_request("delete_request", "POST", "/rest/v1/account_deletion_requests", row, {
    Prefer = "return=minimal",
  }, function(res)
    if res.ok then
      if cb then cb({ ok = true, id = rid }) end
    elseif res.status == 404 then
      if cb then cb({ ok = false, error = "Deletion table missing. Run latest schema.sql in Supabase." }) end
    else
      if cb then cb({ ok = false, error = res.error or "Could not submit deletion request." }) end
    end
  end)
end

-- Directly submit a player Bug Report to Supabase `public.bug_reports`
function M.submit_bug_report(text, diagnostics, cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, error = "Sign in to send report to server." }) end
    return false
  end
  local clean = tostring(text or ""):gsub("[%c]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 1000)
  if #clean < 4 then
    if cb then cb({ ok = false, error = "Enter at least 4 characters." }) end
    return false
  end
  local uid = session.user.id
  local rid = "bug_" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
  local row = {
    id = rid,
    user_id = uid,
    category = "general",
    description = clean,
    diagnostics = type(diagnostics) == "table" and diagnostics or {},
    status = "open",
  }
  return authed_request("bug_report", "POST", "/rest/v1/bug_reports", row, {
    Prefer = "return=minimal",
  }, function(res)
    if res.ok then
      if cb then cb({ ok = true, id = rid }) end
    elseif res.status == 404 then
      if cb then cb({ ok = false, error = "bug_reports table missing. Run schema.sql in Supabase." }) end
    else
      if cb then cb({ ok = false, error = res.error or "Could not send report." }) end
    end
  end)
end

local function record_last_sync(ts, uid)
  last_sync_at = ts
  write_file(LAST_SYNC_FILE, json.encode({ at = ts, userId = tostring(uid or "") }))
end

function M.push_snapshot(snapshot, cb)
  if not M.is_signed_in() then
    set_dirty(true)
    if cb then cb({ ok = false, error = "Not signed in." }) end
    return false
  end
  local uid = session.user.id
  local acc = snapshot.accountSnapshot or {}
  local now_iso = os.date("!%Y-%m-%dT%H:%M:%SZ")
  local prof_payload = {
    id = uid,
    email = session.user.email or "",
    username = sanitize_text(acc.username, 24, "Forgemaster"),
    avatar = sanitize_text(acc.avatar, 40, "vanguard"),
    frame_color = math.max(1, math.min(6, math.floor(tonumber(acc.frameColor) or 1))),
    title_badge = sanitize_text(acc.titleBadge, 32, "Forge Knight"),
    bio = sanitize_text(acc.bio, 80, "Forge Challenger"),
    level = math.max(1, math.floor(tonumber(acc.level) or 1)),
    xp = math.max(0, math.floor(tonumber(acc.xp) or 0)),
    equipped_theme = sanitize_text(acc.equippedTheme, 40, "theme_plum"),
    equipped_sword = sanitize_text(acc.equippedSword, 40, "sword_iron"),
    active_custom_hero_id = acc.activeCustomHeroId,
    starter_hero_id = acc.starterHeroId,
  }
  local state_payload = {
    user_id = uid,
    schema_version = 2,
    client_updated_at = now_iso,
    meta = snapshot.meta or {},
    account_snapshot = acc,
    custom_heroes = snapshot.customHeroes or {},
    save_slots = snapshot.saveSlots or {},
    audio_prefs = snapshot.audioPrefs or {},
    bug_reports = snapshot.bugReports or {},
  }
  status = "syncing"
  return authed_request("push_profile", "POST", "/rest/v1/profiles?on_conflict=id", prof_payload, {
    Prefer = "resolution=merge-duplicates,return=minimal",
  }, function(pr)
    if not pr.ok then
      set_dirty(true, uid); status = "error"; last_error = "Profile: " .. (pr.error or "Sync failed.")
      if cb then cb({ ok = false, error = last_error }) end
      return
    end
    local baseline = read_wallet_baseline(uid)
    local rpc_args = {
      p_user_id = uid,
      p_local_embers = math.max(0, math.floor(tonumber(acc.embers) or 0)),
      p_local_gems = math.max(0, math.floor(tonumber(acc.bankedGems) or 0)),
      p_local_coins = math.max(0, math.floor(tonumber(acc.bankedCoins) or 0)),
    }
    if baseline then
      rpc_args.p_base_embers = baseline.embers
      rpc_args.p_base_gems = baseline.bankedGems
      rpc_args.p_base_coins = baseline.bankedCoins
    end
    authed_request("merge_wallet", "POST", "/rest/v1/rpc/merge_game_wallet_snapshot", rpc_args, nil, function(wr)
      if not wr.ok or type(wr.data) ~= "table" then
        set_dirty(true, uid); status = "error"; last_error = "Wallet: " .. ((wr and wr.error) or "Sync failed.")
        if cb then cb({ ok = false, error = last_error }) end
        return
      end
      acc.embers = math.max(0, math.floor(tonumber(wr.data.embers) or 0))
      acc.bankedGems = math.max(0, math.floor(tonumber(wr.data.banked_gems) or 0))
      acc.bankedCoins = math.max(0, math.floor(tonumber(wr.data.banked_coins) or 0))
      if type(state_payload.meta) == "table" then state_payload.meta.embers = acc.embers end
      save_wallet_baseline(uid, acc)
      authed_request("push_state", "POST", "/rest/v1/player_game_state?on_conflict=user_id", state_payload, {
      Prefer = "resolution=merge-duplicates,return=minimal",
    }, function(res)
      if not res.ok then
        set_dirty(true, uid); status = "error"; last_error = "State: " .. (res.error or "Sync failed.")
        if cb then cb({ ok = false, error = last_error }) end
        return
      end
      local rows = {}
      if type(snapshot.battleReports) == "table" then
        for i = 1, math.min(60, #snapshot.battleReports) do
          local r = snapshot.battleReports[i]
          if type(r) == "table" and r.id then
            local raw_out = tostring(r.outcome or "loss"):lower()
            local safe_out = (raw_out == "win" or raw_out == "loss" or raw_out == "lose" or raw_out == "defeat") and raw_out or "loss"
            rows[#rows + 1] = {
              id = tostring(r.id):sub(1, 80),
              user_id = uid,
              wave = math.max(1, math.floor(tonumber(r.wave) or 1)),
              wave_name = tostring(r.waveName or ""):sub(1, 80),
              arena_id = tostring(r.arenaId or r.biomeId or r.biome or ""):sub(1, 48),
              mode = tostring(r.mode or "campaign"):sub(1, 32),
              commander_id = tostring(r.commanderId or ""):sub(1, 48),
              outcome = safe_out,
              grade = tostring(r.grade or "B"):sub(1, 4),
              total_dmg = math.max(0, math.floor(tonumber(r.totalDmg) or 0)),
              total_heal = math.max(0, math.floor(tonumber(r.totalHeal) or 0)),
              squad_count = math.max(0, math.min(64, math.floor(tonumber(r.squadCount) or 0))),
              mvp_name = tostring(r.mvpName or ""):sub(1, 48),
              duration = math.max(0, math.min(86400, tonumber(r.duration) or 0)),
              payload = r,
            }
          end
        end
      end
      local function push_v2_tables(done_cb)
        -- 1. Append-only purchases ledger (gracefully skips HTTP 404 until schema v2 is run)
        local p_rows = {}
        local hist = type(acc.purchaseHistory) == "table" and acc.purchaseHistory or {}
        for i = 1, math.min(100, #hist) do
          local p = hist[i]
          if type(p) == "table" and tostring(p.mode or "") ~= "tebex_headless" then
            local pid = tostring(p.productId or p.id or "item"):sub(1, 64)
            local rid = tostring(p.receiptId or (pid .. "_" .. tostring(p.at or now_iso) .. "_" .. i)):gsub("%s", "_"):sub(1, 96)
            local cat = tostring(p.category or "currency_pack")
            if cat ~= "currency_pack" and cat ~= "character" and cat ~= "sword" and cat ~= "emote" and cat ~= "theme" and cat ~= "bundle" then cat = "other" end
            local md = tostring(p.mode or "simulated_iap")
            if md ~= "simulated_iap" and md ~= "play_billing" and md ~= "app_store" and md ~= "ember_store" and md ~= "tebex_headless" then md = "simulated_iap" end
            p_rows[#p_rows + 1] = {
              id = rid, user_id = uid, product_id = pid,
              product_name = tostring(p.name or pid):sub(1, 80),
              category = cat, price_label = tostring(p.price or ""):sub(1, 32),
              embers_delta = math.max(-1000000, math.min(10000000, math.floor(tonumber(p.embers) or 0))),
              gems_delta = math.max(0, math.min(1000000, math.floor(tonumber(p.gems) or 0))),
              coins_delta = math.max(0, math.min(1000000, math.floor(tonumber(p.coins) or 0))),
              mode = md, payload = p,
            }
          end
        end
        -- 2. Append-only normalized player_inventory
        local i_rows, seen = {}, {}
        for _, raw_id in ipairs(type(acc.ownedItems) == "table" and acc.ownedItems or {}) do
          if type(raw_id) == "string" and #raw_id > 0 and not seen[raw_id] then
            seen[raw_id] = true
            local it = raw_id:sub(1, 5) == "hero_" and "character"
              or raw_id:sub(1, 6) == "sword_" and "sword"
              or raw_id:sub(1, 6) == "emote_" and "emote"
              or raw_id:sub(1, 6) == "theme_" and "theme" or "other"
            i_rows[#i_rows + 1] = { user_id = uid, item_id = raw_id:sub(1, 64), item_type = it, acquired_via = "store" }
          end
        end
        local function push_bugs()
          local b_rows = {}
          local bugs = type(snapshot.bugReports) == "table" and snapshot.bugReports or {}
          for i = 1, math.min(20, #bugs) do
            local bg = bugs[i]
            if type(bg) == "table" and type(bg.text) == "string" and #bg.text >= 4 then
              local bid = tostring(bg.id or ("bug_" .. tostring(bg.at or i) .. "_" .. i)):gsub("%s", "_"):sub(1, 80)
              b_rows[#b_rows + 1] = {
                id = bid,
                user_id = uid,
                category = "general",
                description = bg.text:gsub("[%c]", " "):sub(1, 1000),
                diagnostics = { app_version = cfg.app_version or "1.0.1" },
                status = "open",
              }
            end
          end
          if #b_rows == 0 then done_cb(); return end
          authed_request("push_bugs", "POST", "/rest/v1/bug_reports?on_conflict=user_id,id", b_rows, {
            Prefer = "resolution=ignore-duplicates,return=minimal",
          }, function() done_cb() end)
        end
        local function push_inv()
          if #i_rows == 0 then push_bugs(); return end
          authed_request("push_inventory", "POST", "/rest/v1/player_inventory?on_conflict=user_id,item_id", i_rows, {
            Prefer = "resolution=ignore-duplicates,return=minimal",
          }, function() push_bugs() end)
        end
        if #p_rows > 0 then
          authed_request("push_purchases", "POST", "/rest/v1/purchases?on_conflict=user_id,id", p_rows, {
            Prefer = "resolution=ignore-duplicates,return=minimal",
          }, function() push_inv() end)
        else
          push_inv()
        end
      end
      local function finish_ok()
        local merged_wallet = {
          embers = math.max(0, math.floor(tonumber(acc.embers) or 0)),
          bankedGems = math.max(0, math.floor(tonumber(acc.bankedGems) or 0)),
          bankedCoins = math.max(0, math.floor(tonumber(acc.bankedCoins) or 0)),
        }
        push_v2_tables(function()
          set_dirty(false, uid)
          local ts = os.date("!%Y-%m-%d %H:%M UTC")
          record_last_sync(ts, uid)
          status = "synced"; last_error = ""
          if cb then cb({ ok = true, syncedAt = ts, wallet = merged_wallet }) end
        end)
      end
      if #rows > 0 then
        authed_request("push_reports", "POST", "/rest/v1/battle_reports?on_conflict=user_id,id", rows, {
          Prefer = "resolution=merge-duplicates,return=minimal",
        }, function(rr)
          if rr.ok then finish_ok()
          else set_dirty(true, uid); status = "error"; last_error = "Reports: " .. (rr.error or "Sync failed."); if cb then cb({ ok = false, error = last_error }) end end
        end)
      else
        finish_ok()
      end
      end)
    end)
  end)
end

function M.pull_snapshot(cb)
  if not M.is_signed_in() then
    if cb then cb({ ok = false, error = "Not signed in." }) end
    return false
  end
  local uid = session.user.id
  status = "syncing"
  return authed_request("pull_profile", "GET", "/rest/v1/profiles?id=eq." .. uid .. "&select=*&limit=1", nil, nil, function(pr)
    if not pr.ok then
      status = "error"; last_error = pr.error or "Profile restore failed."
      if cb then cb({ ok = false, error = last_error }) end
      return
    end
    local profile = (type(pr.data) == "table" and pr.data[1]) or nil
    authed_request("pull_state", "GET", "/rest/v1/player_game_state?user_id=eq." .. uid .. "&select=*&limit=1", nil, nil, function(res)
      if not res.ok then
        status = "error"; last_error = res.error or "Restore failed."
        if cb then cb({ ok = false, error = last_error }) end
        return
      end
      local row = (type(res.data) == "table" and res.data[1]) or nil
      authed_request("pull_reports", "GET", "/rest/v1/battle_reports?user_id=eq." .. uid .. "&select=*&order=fought_at.desc&limit=60", nil, nil, function(rr)
        if not rr.ok then
          status = "error"; last_error = rr.error or "Battle reports restore failed."
          if cb then cb({ ok = false, error = last_error }) end
          return
        end
        local rep_list = {}
        for _, it in ipairs(type(rr.data) == "table" and rr.data or {}) do
          rep_list[#rep_list + 1] = (type(it.payload) == "table" and it.payload.id) and it.payload or it
        end
        local ts = os.date("!%Y-%m-%d %H:%M UTC")
        if profile then
          local wallet = {
            embers = tonumber(profile.embers) or 0,
            bankedGems = tonumber(profile.banked_gems) or 0,
            bankedCoins = tonumber(profile.banked_coins) or 0,
          }
          save_wallet_baseline(uid, wallet)
        end
        record_last_sync(ts, uid)
        status = "synced"; last_error = ""
        local has_any = (row ~= nil) or (profile ~= nil) or (#rep_list > 0)
        if cb then
          cb({
            ok = true,
            exists = has_any,
            snapshot = has_any and {
              profile = profile,
              meta = (row and row.meta) or {},
              accountSnapshot = (function()
                local a = {}
                for k, v in pairs((row and row.account_snapshot) or {}) do a[k] = v end
                if profile then
                  a.embers = tonumber(profile.embers) or 0
                  a.bankedGems = tonumber(profile.banked_gems) or 0
                  a.bankedCoins = tonumber(profile.banked_coins) or 0
                  local plv = tonumber(profile.level)
                  if plv and (a.level == nil or plv >= (tonumber(a.level) or 0)) then
                    a.level = plv
                    if profile.xp ~= nil then a.xp = tonumber(profile.xp) or 0 end
                  end
                end
                return a
              end)(),
              customHeroes = (row and row.custom_heroes) or {},
              saveSlots = (row and row.save_slots) or {},
              audioPrefs = (row and row.audio_prefs) or {},
              bugReports = (row and row.bug_reports) or {},
              battleReports = rep_list,
            } or nil,
          })
        end
      end)
    end)
  end)
end

function M.schedule_sync(snapshot_fn)
  if not cfg.is_configured() or not M.is_signed_in() then return end
  set_dirty(true, session.user.id)
  status = "pending"
  pending_snapshot_fn = snapshot_fn
  debounce_timer = cfg.sync_debounce_seconds or 0.35
  retry_timer = 5.0
end

-- Immediately push local changes to Supabase without waiting for debounce (instant cross-device sync).
function M.sync_now(snapshot_fn, cb)
  if not cfg.is_configured() or not M.is_signed_in() then return false end
  debounce_timer = nil
  pending_snapshot_fn = snapshot_fn or M._provider
  set_dirty(true, session.user.id)
  status = "syncing"
  retry_timer = 5.0
  local fn = pending_snapshot_fn
  if not fn then return false end
  local ok, snap = pcall(fn)
  if not ok or not snap then return false end
  return M.push_snapshot(snap, cb)
end

function M.set_snapshot_provider(snapshot_fn)
  pending_snapshot_fn = pending_snapshot_fn or snapshot_fn
  M._provider = snapshot_fn
end

function M.update(dt)
  if debounce_timer then
    debounce_timer = debounce_timer - dt
    if debounce_timer <= 0 and not active_req and #req_queue == 0 then
      debounce_timer = nil
      local fn = pending_snapshot_fn or M._provider
      pending_snapshot_fn = nil
      if fn then
        local ok, snap = pcall(fn)
        if ok and snap then M.push_snapshot(snap, nil) end
      end
    end
  elseif dirty and M.is_signed_in() and not active_req and #req_queue == 0 then
    retry_timer = retry_timer - dt
    if retry_timer <= 0 then
      retry_timer = 5.0
      local fn = pending_snapshot_fn or M._provider
      if fn then
        local ok, snap = pcall(fn)
        if ok and snap then M.push_snapshot(snap, nil) end
      end
    end
  end

  if not active_req then
    launch_next()
    return
  end
  local raw = active_req.channel:pop()
  if raw == nil then return end
  local req = active_req
  active_req = nil
  -- Drop stale in-flight responses if user signed out or switched accounts mid-request!
  if req.epoch ~= session_epoch then
    launch_next()
    return
  end
  local parsed = json.decode(raw) or { ok = false, error = "Bad response" }
  if parsed.ok and type(parsed.body) == "string" and #parsed.body > 0 then
    parsed.data = json.decode(parsed.body)
  elseif not parsed.ok and not parsed.error then
    local err_tbl = (type(parsed.body) == "string" and #parsed.body > 0) and json.decode(parsed.body) or nil
    parsed.error = (type(err_tbl) == "table" and (err_tbl.msg or err_tbl.error_description or err_tbl.message or err_tbl.error)) or ("HTTP " .. tostring(parsed.status or 0))
  end
  if req.callback then pcall(req.callback, parsed) end
  launch_next()
end

return M
