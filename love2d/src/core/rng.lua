-- Deterministic Seeded PRNG (exact in IEEE-754 double; zero Lua 5.3 bitwise deps).
-- Uses Lehmer / Park-Miller MINSTD (multiplier 48271, mod 2147483647) with split streams.
local MOD = 2147483647
local MUL = 48271

local function hash_seed(str)
  local s = tostring(str or "FORGE-777")
  local h = 5381
  for i = 1, #s do
    h = (h * 33 + s:byte(i)) % MOD
  end
  if h <= 0 then h = 1 end
  return h
end

local Stream = {}
Stream.__index = Stream

function Stream.new(seed)
  local st = type(seed) == "number" and (math.floor(math.abs(seed)) % MOD) or hash_seed(seed)
  if st <= 0 then st = 1 end
  return setmetatable({ state = st }, Stream)
end

function Stream:next_float()
  self.state = (self.state * MUL) % MOD
  return (self.state - 1) / (MOD - 1)
end

function Stream:int(min_v, max_v)
  if max_v <= min_v then return min_v end
  return min_v + math.floor(self:next_float() * (max_v - min_v + 1))
end

function Stream:chance(prob)
  return self:next_float() < (prob or 0)
end

function Stream:pick(arr)
  if not arr or #arr == 0 then return nil end
  return arr[self:int(1, #arr)]
end

function Stream:weighted(entries)
  local total = 0
  for i = 1, #entries do
    local w = entries[i].weight or 0
    if w > 0 then total = total + w end
  end
  if total <= 0 then return entries[1] and entries[1].id or nil end
  local roll = self:next_float() * total
  local acc = 0
  for i = 1, #entries do
    local w = entries[i].weight or 0
    if w > 0 then
      acc = acc + w
      if roll <= acc then return entries[i].id end
    end
  end
  return entries[#entries].id
end

function Stream:shuffle(arr)
  local copy = {}
  for i = 1, #arr do copy[i] = arr[i] end
  for i = #copy, 2, -1 do
    local j = self:int(1, i)
    copy[i], copy[j] = copy[j], copy[i]
  end
  return copy
end

local RngService = {}
RngService.__index = RngService

local STREAM_NAMES = { "slot", "combat", "rewards", "enemies", "map" }

function RngService.new(seed_label)
  local label = tostring(seed_label or "FORGE-777")
  local svc = setmetatable({
    seedLabel = label,
    streams = {},
  }, RngService)
  for i = 1, #STREAM_NAMES do
    local name = STREAM_NAMES[i]
    svc.streams[name] = Stream.new(label .. ":" .. name)
  end
  return svc
end

function RngService:stream(name)
  if not self.streams[name] then
    self.streams[name] = Stream.new(self.seedLabel .. ":" .. tostring(name))
  end
  return self.streams[name]
end

function RngService:snapshot()
  local snap = { seedLabel = self.seedLabel, states = {} }
  for name, st in pairs(self.streams) do
    snap.states[name] = st.state
  end
  return snap
end

function RngService.restore(snap)
  local svc = RngService.new(snap and snap.seedLabel or "FORGE-777")
  if snap and snap.states then
    for name, st_val in pairs(snap.states) do
      svc.streams[name] = Stream.new(st_val)
    end
  end
  return svc
end

return {
  Stream = Stream,
  RngService = RngService,
  hash_seed = hash_seed,
}
