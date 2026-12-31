# LongLast — LÖVE2D 11.5 (Android & Windows PC)

**Developed by Habar Studio** · **v1.0.1** (Android `versionCode 2` · Windows x64)

Single source tree for both the **Android APK** (`com.longlast.love2d`) and the **Windows PC x64** build (`LongLast.exe`).

## Architecture
- `conf.lua` / `main.lua` — LÖVE2D 11.5 windowing, resizable desktop fullscreen (`F11` / `Alt+Enter`), `Ctrl+V` paste, Android touch & back button (`acback`), edge-to-edge `960×540` safe layout.
- `src/data/` — Data-driven definitions:
  - `content.lua`: 8 Biomes/Arenas, 6 Commanders, 10 Units, 20 Branching Evolutions, 8 Enemy Archetypes, 5 Bosses.
  - `items.lua`: 8 Paylines, 12 Symbols (incl. `slag`, `curse`, `wild`), 10 Cores, 12 Relics, 10 Equipment, 6 Traits, 3 Elements, 8 Imprints.
  - `meta.lua`: 12 Waves, 6 Bonds, 6 Destiny Mods, 4 Fate Debt Pacts, 5 Rival Commanders, 8 Branching Map Nodes, 20 Synergies, 10 Achievements, 12 Skill Tree Upgrades.
  - `store_catalog.lua`, `arena_maps.lua`, `emotes.lua`, `legal.lua` — 8 Store Heroes, 6 Swords, 6 paid Emotes (10 total), 8 Themes, 8 Currency Packs, 8 Arena Maps.
- `src/core/` — Pure Lua simulation + cross-platform networking:
  - Gameplay: `json.lua`, `rng.lua`, `registry.lua`, `payline.lua`, `slot_engine.lua`, `economy.lua`, `units.lua`, `combat.lua`, `director.lua`, `rewards.lua`, `save.lua`, `run_manager.lua`, `accounts.lua`, `custom_heroes.lua`.
  - Cloud/Ops: `https_loader.lua` (`https.dll` on Windows / `libhttps.so` on Android), `supabase_config.lua`, `supabase_sync.lua`, `sentry_logger.lua`, `posthog_analytics.lua`, `updater.lua`.
- `src/audio/audio_manager.lua` — Hybrid CC0 recorded Foley + procedural SFX and streamed `battle_theme.wav` BGM.
- `src/gfx/` — HD cover/arena/sprite loader (`hd_assets.lua`), pixel fallback sprites (`sprites.lua`), slot cabinet (`slot_view.lua`), combat renderer (`battle_view.lua`), immediate-mode UI (`ui_widgets.lua`).
- `src/screens/app.lua` — Complete screen router (Splash, Auth Gate, Menu, Account Hub, Store, Hero Forge, Skill Tree, World Maps, Prep, Combat, Shop, Rewards, Codex, Odds, Debt, Destiny, Stats, Lab, Settings, Pause, Results).

## Builds & Downloads
Windows PC and Android are built as **separate** artifacts in GitHub Actions:
- **Windows PC:** artifact `longlast-windows-x64` → `LongLast-1.0.1-Windows-x64.zip` (extract all files and run `LongLast.exe`).
- **Android:** artifact `longlast-love2d-android-apk` → signed release `.apk`.

## Running From Source
Install **LÖVE 11.5** (`https://love2d.org`), then:
```bash
love love2d
```

## Tests
```bash
cd love2d
lua5.1 tests/run_tests.lua
lua5.1 tests/love_smoke.lua
luajit tests/balance_sim.lua
```
