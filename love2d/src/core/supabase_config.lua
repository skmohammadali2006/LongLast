-- LongLast — Supabase Client Configuration (LÖVE2D Android APK)
-- Paste your Supabase Project URL and public anon/publishable key below.
-- SECURITY: NEVER put a `service_role` or `sb_secret_` key in client code!
local M = {
  url = "",            -- e.g. "https://xxxxxxxxxxxx.supabase.co"
  anon_key = "",       -- e.g. "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..." or "sb_publishable_..."
  app_version = "1.0.0",
  timeout_seconds = 6,
  sync_debounce_seconds = 2.0,
}

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local function b64_decode(s)
  s = tostring(s or ""):gsub("-", "+"):gsub("_", "/"):gsub("[^" .. B64 .. "=]", "")
  local out = {}
  local i = 1
  while i <= #s do
    local a = (B64:find(s:sub(i, i), 1, true) or 1) - 1
    local b = (B64:find(s:sub(i + 1, i + 1), 1, true) or 1) - 1
    local c_ch = s:sub(i + 2, i + 2)
    local d_ch = s:sub(i + 3, i + 3)
    local c = (c_ch ~= "" and c_ch ~= "=") and ((B64:find(c_ch, 1, true) or 1) - 1) or 0
    local d = (d_ch ~= "" and d_ch ~= "=") and ((B64:find(d_ch, 1, true) or 1) - 1) or 0
    local n = a * 262144 + b * 4096 + c * 64 + d
    out[#out + 1] = string.char(math.floor(n / 65536) % 256)
    if c_ch ~= "" and c_ch ~= "=" then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
    if d_ch ~= "" and d_ch ~= "=" then out[#out + 1] = string.char(n % 256) end
    i = i + 4
  end
  return table.concat(out)
end

function M.normalize_url(u)
  local s = tostring(u or M.url or ""):gsub("^%s+", ""):gsub("%s+$", "")
  return s:gsub("/+$", "")
end

function M.is_secret_key(k)
  local key = tostring(k or M.anon_key or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if key == "" then return false end
  if key:sub(1, 10) == "sb_secret_" then return true end
  local p1, p2, p3 = key:match("^([^%.]+)%.([^%.]+)%.([^%.]+)$")
  if p1 and p2 and p3 then
    local payload = b64_decode(p2)
    if payload:find('"role"%s*:%s*"service_role"') then return true end
  end
  return false
end

function M.is_valid_url(u)
  local url = M.normalize_url(u)
  if url == "" or url:sub(1, 8) ~= "https://" or url:find("YOUR%-PROJECT") then return false end
  if url:find("[%s%?#]") then return false end
  local host = url:match("^https://([a-zA-Z0-9%.%-]+)")
  return host ~= nil and host:find("%.") ~= nil
end

function M.get_config_issue(u, k)
  local url = tostring(u ~= nil and u or M.url or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local key = tostring(k ~= nil and k or M.anon_key or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if url == "" and key == "" then return "not_set" end
  if M.is_secret_key(key) then return "secret_key_blocked" end
  if not M.is_valid_url(url) then return "invalid_url" end
  if #key < 16 then return "invalid_key" end
  return nil
end

function M.is_configured()
  return M.get_config_issue() == nil
end

return M
