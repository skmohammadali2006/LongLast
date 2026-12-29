-- Minimal pure-Lua 5.1 / LuaJIT JSON encoder & decoder (zero external deps).
local json = {}

local function escape_str(s)
  local map = {
    ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b',
    ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t',
  }
  return '"' .. s:gsub('[%z\1-\31\\"]', function(c)
    return map[c] or string.format('\\u%04x', c:byte())
  end) .. '"'
end

local function is_array(t)
  local count = 0
  local max_i = 0
  for k, _ in pairs(t) do
    if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
      return false
    end
    count = count + 1
    if k > max_i then max_i = k end
  end
  return count == max_i
end

local function encode_val(v, seen)
  local tv = type(v)
  if tv == "nil" then return "null" end
  if tv == "boolean" then return v and "true" or "false" end
  if tv == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "0" end
    return string.format("%.10g", v)
  end
  if tv == "string" then return escape_str(v) end
  if tv ~= "table" then return "null" end
  if seen[v] then error("JSON circular reference") end
  seen[v] = true
  local out = {}
  if is_array(v) then
    for i = 1, #v do out[i] = encode_val(v[i], seen) end
    seen[v] = nil
    return "[" .. table.concat(out, ",") .. "]"
  else
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for i = 1, #keys do
      local k = keys[i]
      out[#out + 1] = escape_str(tostring(k)) .. ":" .. encode_val(v[k], seen)
    end
    seen[v] = nil
    return "{" .. table.concat(out, ",") .. "}"
  end
end

function json.encode(v)
  return encode_val(v, {})
end

-- Recursive-descent parser
function json.decode(str)
  if type(str) ~= "string" then return nil, "expected string" end
  local pos = 1
  local len = #str
  local MAX_DEPTH = 64

  local function skip_ws()
    while pos <= len do
      local b = str:byte(pos)
      if b == 32 or b == 9 or b == 10 or b == 13 then pos = pos + 1 else break end
    end
  end

  local parse_value

  local function parse_string()
    pos = pos + 1 -- skip "
    local buf = {}
    while pos <= len do
      local ch = str:sub(pos, pos)
      if ch == '"' then
        pos = pos + 1
        return table.concat(buf)
      elseif ch == "\\" then
        pos = pos + 1
        local esc = str:sub(pos, pos)
        if esc == '"' or esc == "\\" or esc == "/" then buf[#buf + 1] = esc
        elseif esc == "b" then buf[#buf + 1] = "\b"
        elseif esc == "f" then buf[#buf + 1] = "\f"
        elseif esc == "n" then buf[#buf + 1] = "\n"
        elseif esc == "r" then buf[#buf + 1] = "\r"
        elseif esc == "t" then buf[#buf + 1] = "\t"
        elseif esc == "u" then
          local hex = str:sub(pos + 1, pos + 4)
          local code = tonumber(hex, 16) or 63
          if code < 128 then buf[#buf + 1] = string.char(code) else buf[#buf + 1] = "?" end
          pos = pos + 4
        else
          buf[#buf + 1] = esc
        end
        pos = pos + 1
      else
        buf[#buf + 1] = ch
        pos = pos + 1
      end
    end
    error("unterminated string")
  end

  local function parse_number()
    local start = pos
    if str:sub(pos, pos) == "-" then pos = pos + 1 end
    while pos <= len and str:sub(pos, pos):match("[0-9]") do pos = pos + 1 end
    if str:sub(pos, pos) == "." then
      pos = pos + 1
      while pos <= len and str:sub(pos, pos):match("[0-9]") do pos = pos + 1 end
    end
    local e = str:sub(pos, pos)
    if e == "e" or e == "E" then
      pos = pos + 1
      local sg = str:sub(pos, pos)
      if sg == "+" or sg == "-" then pos = pos + 1 end
      while pos <= len and str:sub(pos, pos):match("[0-9]") do pos = pos + 1 end
    end
    local n = tonumber(str:sub(start, pos - 1))
    if not n then error("invalid number at " .. start) end
    return n
  end

  local function parse_array(depth)
    if depth > MAX_DEPTH then error("max nesting depth exceeded") end
    pos = pos + 1 -- skip [
    local arr = {}
    skip_ws()
    if str:sub(pos, pos) == "]" then pos = pos + 1; return arr end
    while pos <= len do
      arr[#arr + 1] = parse_value(depth + 1)
      skip_ws()
      local ch = str:sub(pos, pos)
      if ch == "]" then pos = pos + 1; return arr end
      if ch ~= "," then error("expected , or ] at " .. pos) end
      pos = pos + 1
    end
    error("unterminated array")
  end

  local function parse_object(depth)
    if depth > MAX_DEPTH then error("max nesting depth exceeded") end
    pos = pos + 1 -- skip {
    local obj = {}
    skip_ws()
    if str:sub(pos, pos) == "}" then pos = pos + 1; return obj end
    while pos <= len do
      skip_ws()
      if str:sub(pos, pos) ~= '"' then error("expected string key at " .. pos) end
      local key = parse_string()
      skip_ws()
      if str:sub(pos, pos) ~= ":" then error("expected : at " .. pos) end
      pos = pos + 1
      obj[key] = parse_value(depth + 1)
      skip_ws()
      local ch = str:sub(pos, pos)
      if ch == "}" then pos = pos + 1; return obj end
      if ch ~= "," then error("expected , or } at " .. pos) end
      pos = pos + 1
    end
    error("unterminated object")
  end

  parse_value = function(depth)
    depth = depth or 0
    skip_ws()
    local ch = str:sub(pos, pos)
    if ch == '"' then return parse_string() end
    if ch == "[" then return parse_array(depth) end
    if ch == "{" then return parse_object(depth) end
    if ch == "-" or ch:match("[0-9]") then return parse_number() end
    if str:sub(pos, pos + 3) == "true" then pos = pos + 4; return true end
    if str:sub(pos, pos + 4) == "false" then pos = pos + 5; return false end
    if str:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil end
    error("unexpected token at " .. pos)
  end

  local ok, result = pcall(function()
    local val = parse_value(0)
    skip_ws()
    if pos <= len then error("trailing characters at " .. pos) end
    return val
  end)
  if not ok then return nil, result end
  return result
end

return json
