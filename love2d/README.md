# FATEFORGE — LÖVE2D (Lua 5.1 / LuaJIT) Edition

Original clean-room single-player roguelite 3×3 slot-based tactical auto-battler defense game written in **Lua / LÖVE2D 11.5**.

## Architecture
- `conf.lua` / `main.lua` — LÖVE2D 11.5 windowing, nearest-neighbor crisp `960×540` virtual canvas scaling, input mapping.
- `src/data/` — Data-driven definitions:
  - `content.lua`: 4 Environmental Biomes, 6 Commanders, 10 Units, 20 Branching Evolutions, 8 Enemy Archetypes, 5 Bosses.
  - `items.lua`: 8 Paylines, 12 Symbols (incl. `slag`, `curse`, `wild`), 10 Cores, 12 Relics, 10 Equipment, 6 Traits, 3 Elements, 8 Imprints.
  - `meta.lua`: 12 Waves, 6 Bonds, 6 Destiny Mods, 4 Fate Debt Pacts, 5 Rival Commanders, 8 Branching Map Nodes, 20 Synergies, 10 Achievements, 6 Meta Upgrades.
- `src/core/` — Pure Lua simulation (zero `love.*` deps; 100% testable under `luajit` / `lua5.1`):
  - `json.lua`, `rng.lua`, `registry.lua`, `payline.lua`, `slot_engine.lua`, `economy.lua`, `units.lua`, `combat.lua`, `director.lua`, `rewards.lua`, `save.lua`, `run_manager.lua`.
- `src/audio/audio_manager.lua` — Procedural 16-bit PCM `love.sound.newSoundData` SFX + looping tavern arpeggio BGM with independent SFX/Music toggles and Master Volume.
- `src/gfx/` — Warm plum-charcoal & cream-parchment tabletop pixel-art UI, procedural `ImageData` sprites with 1px silhouette rims, hanging slot cabinet with ruby pull lever, 4-biome battlefield with beams/telegraphs/popups.
- `src/screens/app.lua` — Complete screen router (Splash, Menu, 3 Save Slots, Prep, Combat, Shop, Rewards, Branching World Map, 4-Mode Absorb, Evolve, Collection/Synergy Book, Odds, Debt, Destiny, Stats, Lab, Upgrades, Settings, Pause, Results).

## How to Run
### PC (Windows / macOS / Linux)
Install **LÖVE 11.5** (`https://love2d.org`), then run:
```bash
love fateforge-love2d
# or run the packaged archive:
love fateforge.love
```

### Android
Install **LÖVE for Android** from Google Play / F-Droid and open `fateforge.love`.

### Headless Tests & Balance Simulation (No GUI required)
```bash
luajit tests/run_tests.lua
luajit tests/balance_sim.lua
```
