-- FATEFORGE LÖVE2D — 10 Battle Emotes Catalog
local M = {}

M.EMOTES = {
  { id = "emote_gg",     label = "GG!",     cost = 0,  bg = { 1.00, 0.95, 0.78 }, border = { 0.85, 0.47, 0.02 }, accent = { 0.96, 0.62, 0.04 }, glyph = "star" },
  { id = "emote_charge", label = "CHARGE!", cost = 0,  bg = { 1.00, 0.89, 0.89 }, border = { 0.73, 0.11, 0.11 }, accent = { 0.94, 0.27, 0.27 }, glyph = "sword" },
  { id = "emote_hold",   label = "HOLD!",   cost = 0,  bg = { 0.86, 0.92, 1.00 }, border = { 0.11, 0.31, 0.85 }, accent = { 0.23, 0.51, 0.96 }, glyph = "shield" },
  { id = "emote_nice",   label = "NICE!",   cost = 0,  bg = { 0.86, 0.99, 0.91 }, border = { 0.08, 0.50, 0.24 }, accent = { 0.13, 0.77, 0.37 }, glyph = "spark" },
  { id = "emote_crown",  label = "KING!",   cost = 25, bg = { 1.00, 0.98, 0.76 }, border = { 0.63, 0.38, 0.03 }, accent = { 0.92, 0.70, 0.03 }, glyph = "crown" },
  { id = "emote_laugh",  label = "HAHA!",   cost = 25, bg = { 1.00, 0.93, 0.84 }, border = { 0.76, 0.25, 0.05 }, accent = { 0.98, 0.45, 0.09 }, glyph = "grin" },
  { id = "emote_boom",   label = "BOOM!",   cost = 30, bg = { 1.00, 0.89, 0.90 }, border = { 0.75, 0.07, 0.24 }, accent = { 0.98, 0.44, 0.52 }, glyph = "burst" },
  { id = "emote_ez",     label = "EZ!",     cost = 30, bg = { 0.95, 0.91, 1.00 }, border = { 0.49, 0.13, 0.81 }, accent = { 0.66, 0.33, 0.97 }, glyph = "gem" },
  { id = "emote_cold",   label = "COLD!",   cost = 35, bg = { 0.88, 0.95, 1.00 }, border = { 0.01, 0.41, 0.63 }, accent = { 0.22, 0.74, 0.97 }, glyph = "ice" },
  { id = "emote_rip",    label = "RIP!",    cost = 40, bg = { 0.89, 0.91, 0.94 }, border = { 0.20, 0.25, 0.33 }, accent = { 0.39, 0.45, 0.55 }, glyph = "skull" },
}

function M.get(id)
  for _, e in ipairs(M.EMOTES) do
    if e.id == id then return e end
  end
  return M.EMOTES[1]
end

return M
