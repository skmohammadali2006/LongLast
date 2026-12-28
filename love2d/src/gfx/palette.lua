-- Warm Plum-Charcoal & Cream Parchment Tabletop Palette (LÖVE 0..1 RGBA)
local P = {
  bgOuter     = { 0.11, 0.15, 0.25, 1 },
  plumDark    = { 0.05, 0.08, 0.14, 1 },
  plumMid     = { 0.15, 0.20, 0.31, 1 },
  plumHi      = { 0.22, 0.29, 0.44, 1 },
  plumSoft    = { 0.18, 0.24, 0.37, 1 },
  parchLight  = { 0.94, 0.90, 0.77, 1 },
  parch       = { 0.87, 0.83, 0.67, 1 },
  parchShade  = { 0.77, 0.71, 0.54, 1 },
  ink         = { 0.16, 0.13, 0.15, 1 },
  inkSoft     = { 0.36, 0.30, 0.32, 1 },
  gold        = { 0.83, 0.65, 0.29, 1 },
  goldLight   = { 1.00, 0.94, 0.68, 1 },
  goldDark    = { 0.58, 0.40, 0.10, 1 },
  crimson     = { 0.85, 0.27, 0.27, 1 },
  crimsonDark = { 0.49, 0.12, 0.14, 1 },
  jade        = { 0.31, 0.72, 0.38, 1 },
  sky         = { 0.33, 0.73, 0.91, 1 },
  skyDark     = { 0.13, 0.36, 0.52, 1 },
  violet      = { 0.69, 0.44, 0.91, 1 },
  textLight   = { 0.96, 0.93, 0.86, 1 },
  textDim     = { 0.75, 0.70, 0.71, 1 },
}

-- Smoothly mutates palette in-place so ALL panels, buttons, HUD & borders adapt live!
function P.apply_theme(th)
  if not th then return end
  local bg, hi, dark, ac = th.bg, th.hi, th.dark, th.accent
  P.bgOuter  = { bg[1] * 0.88, bg[2] * 0.88, bg[3] * 0.88, 1 }
  P.plumDark = { dark[1], dark[2], dark[3], 1 }
  P.plumMid  = { bg[1], bg[2], bg[3], 1 }
  P.plumHi   = { hi[1], hi[2], hi[3], 1 }
  P.plumSoft = { (bg[1] + hi[1]) * 0.5, (bg[2] + hi[2]) * 0.5, (bg[3] + hi[3]) * 0.5, 1 }
  P.gold     = { ac[1], ac[2], ac[3], 1 }
  P.goldLight = { math.min(1, ac[1] + 0.22), math.min(1, ac[2] + 0.22), math.min(1, ac[3] + 0.22), 1 }
  if th.light then
    P.textLight = { 0.11, 0.13, 0.18, 1 }
    P.textDim   = { 0.32, 0.35, 0.42, 1 }
  else
    P.textLight = { 0.96, 0.93, 0.86, 1 }
    P.textDim   = { 0.75, 0.72, 0.74, 1 }
  end
end

return P
