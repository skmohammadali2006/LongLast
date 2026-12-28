# Deliverable 4: UI and Screen Inventory (Black-Box Notes)

> Text-only structural analysis from public descriptions, guides, and patch notes (accessed 2026-12-27). Zero protected artwork extracted or reused.

| Screen / Panel | Purpose | Key Information Displayed | Primary Controls | Navigation Paths | Evidence Status |
|---|---|---|---|---|---|
| **Main Menu** | Entry point & run hub | Title, Play, Meta Progression, Settings, Quit | Mouse / Keyboard / Full Controller | → Stage Select, Meta Tree, Settings | OFFICIALLY DOCUMENTED (controller) / INFERRED (layout) |
| **Stage & Difficulty Select** | Choose battlefield and challenge tier | Stage list (*Open Forest*, *Lost Ruins*, etc.), difficulty, Endless toggle | Select, Confirm, Back | Main Menu ↔ Active Run | INFERRED |
| **Main Gameplay Screen (Prep + Combat)** | Combined slot, battlefield & HUD workspace | Battlefield grid, 3x3 slot machine, wave counter, lives, Gold, Blue Essence, active Cores/items, speed toggle (x1–x3) | Spin, Nudge, Drag/Place Unit, Lock Unit, Absorb, Start Wave, Pause | ↔ Unit Detail, Shop/Reward, Pause | OFFICIALLY DOCUMENTED (3x3, Lock, x3 speed) / INFERRED (layout) |
| **Unit Detail / Promotion Panel** | Inspect carry stats, imprints & class evolution | HP/ATK/etc., star/absorption level, skill/imprint slots (1 for std, 2 for adv), Lock toggle, faction badge | Lock, Absorb, Select Evolution | Gameplay overlay | INFERRED |
| **Shop / Reward / Contract Overlay** | Between-wave upgrades & RNG mitigation | Core & item offers, prices, Blue Essence reroll button, Mercenary Contract ("Later" option) | Buy, Reroll, Skip, Defer ("Later") | Post-wave → Gameplay Prep | OFFICIALLY DOCUMENTED ("Later" button) / INFERRED (shop layout) |
| **Pause Menu** | Halt simulation & manage run exit | Resume, Settings, Shortcut toggles, Give Up (with payout) | Resume, Toggle, Give Up | Gameplay overlay → Run Results | OFFICIALLY DOCUMENTED (Give Up, shortcut toggles) |
| **Run Results Screen** | Summarize victory/defeat & meta rewards | Wave reached, clear status, earned Originite, Endless continuation/leaderboard | Continue, Retry, Main Menu | Gameplay → Main Menu / Meta Tree | OFFICIALLY DOCUMENTED (leaderboard/payout) / INFERRED (layout) |
| **Meta-Progression Tree** | Spend persistent currency between runs | Unlock nodes, Originite balance, locked unit/Core previews | Purchase Node, Back | Main Menu ↔ Stage Select | INFERRED |

## UI/UX Lessons Applied to Fateforge
1. **Separate Prep and Combat clearly** so players never misclick Spin/Absorb during chaotic wave resolution.
2. **High readability & crisp contrast** (reviews noted late-game pixel-art visual clutter in *Slotbound*).
3. **Explicit lock state & confirmation preview** before sacrificing any unit — show exact *gains* and *losses*.
4. **Adaptive desktop + mobile-friendly layout** using clean scalable UI containers instead of cramped single-frame overcrowding.
5. **Tooltips / inline Probability Lens** so odds, paylines, and synergy tags are legible without leaving the game for a wiki.
