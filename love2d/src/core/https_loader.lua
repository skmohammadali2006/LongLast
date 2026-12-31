-- Unified cross-platform lua-https loader (Windows https.dll, Android libhttps.so, LOVE 12 built-in)
-- Safe when launched from a shortcut or different working directory via getSourceBaseDirectory().
local M = {}

function M.get_base_dir()
  if type(love) == "table" and love.filesystem and love.filesystem.getSourceBaseDirectory then
    local ok, d = pcall(love.filesystem.getSourceBaseDirectory)
    if ok and type(d) == "string" and #d > 0 then
      return (d:gsub("[/\\]+$", ""))
    end
  end
  return nil
end

function M.add_search_paths(base_dir)
  local d = base_dir or M.get_base_dir()
  if not d or #d == 0 then return end
  local win_d = d:gsub("/", "\\")
  local posix_d = d:gsub("\\", "/")
  local extra = win_d .. "\\?.dll;" .. posix_d .. "/?.dll;" .. posix_d .. "/lib?.so;" .. posix_d .. "/?.so;"
  if type(package) == "table" and type(package.cpath) == "string" and not package.cpath:find(posix_d, 1, true) then
    package.cpath = extra .. package.cpath
  end
end

function M.load(base_dir)
  M.add_search_paths(base_dir)
  local ok_lh, lhttps = pcall(require, "https")
  if ok_lh and lhttps and lhttps.request then return lhttps end

  local d = base_dir or M.get_base_dir()
  local candidates = {}
  if d and #d > 0 then
    local win_d = d:gsub("/", "\\")
    local posix_d = d:gsub("\\", "/")
    candidates[#candidates + 1] = win_d .. "\\https.dll"
    candidates[#candidates + 1] = posix_d .. "/https.dll"
    candidates[#candidates + 1] = posix_d .. "/libhttps.so"
  end
  candidates[#candidates + 1] = "https.dll"
  candidates[#candidates + 1] = "libhttps.so"

  for _, path in ipairs(candidates) do
    local ok_dl, fn = pcall(package.loadlib, path, "luaopen_https")
    if ok_dl and type(fn) == "function" then
      local ok_m, mod = pcall(fn)
      if ok_m and mod and mod.request then return mod end
    end
  end
  return nil
end

function M.has_tls(base_dir)
  if M.load(base_dir) then return true end
  if pcall(require, "ssl.https") then return true end
  return false
end

return M
