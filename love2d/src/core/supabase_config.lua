-- LongLast — Supabase Client Configuration (LÖVE2D Android APK)
-- Paste your Supabase Project URL and public anon/publishable key below.
-- WARNING: NEVER put your `service_role` secret key in client code!
local M = {
  url = "",            -- e.g. "https://xxxxxxxxxxxx.supabase.co"
  anon_key = "",       -- e.g. "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
  app_version = "1.0.0",
  timeout_seconds = 6,
  sync_debounce_seconds = 2.0,
}

function M.normalize_url(u)
  local s = tostring(u or M.url or ""):gsub("^%s+", ""):gsub("%s+$", "")
  return s:gsub("/+$", "")
end

function M.is_configured()
  local u = M.normalize_url(M.url)
  local k = tostring(M.anon_key or ""):gsub("^%s+", ""):gsub("%s+$", "")
  return u:sub(1, 8) == "https://" and #k >= 16 and not u:find("YOUR%-PROJECT")
end

return M
