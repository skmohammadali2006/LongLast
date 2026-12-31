# LongLast

**Developed by Habar Studio** · Current release: **v1.0.1** (Android `versionCode 2` · Windows x64)

Tactical roguelite 3×3 slot auto-battler built with **LÖVE2D 11.5** (`love2d/`), sharing the exact same gameplay, artwork, audio, saves, and cloud sync across **Android** and **Windows PC**.

## Downloads (Separate Artifacts)

Android and Windows PC are built as **separate** GitHub Actions artifacts — downloading the Windows `.zip` gives you the **Windows PC version only** (not the Android APK).

| Platform | Workflow | Artifact Name | File Inside |
|---|---|---|---|
| **Windows PC (x64)** | `Build LÖVE2D Windows PC (.exe)` | `longlast-windows-x64` | `LongLast-1.0.1-Windows-x64.zip` (`LongLast.exe` + `https.dll` + LÖVE 11.5 DLLs + `README.txt`) |
| **Android** | `Build LÖVE2D Android APK` | `longlast-love2d-android-apk` | Signed release `.apk` (bundle ID `com.longlast.love2d`, includes `libhttps.so`) |

### Windows PC Setup
1. Download `longlast-windows-x64` from GitHub Actions and extract the **entire** `.zip` (keep `LongLast.exe` next to all `.dll` files, including `https.dll`).
2. Double-click `LongLast.exe`.

### Android Setup
1. Download `longlast-love2d-android-apk` from GitHub Actions.
2. Enable *Install unknown apps* once in Android Settings, then install the `.apk`.

## Controls (Windows PC)
| Key | Action |
|---|---|
| `F11` / `Alt+Enter` | Toggle Fullscreen / Windowed (resizable) |
| `Space` | Spin the 3×3 reel |
| `Enter` | Start battle (in combat prep) / Next field (in Sign In) |
| `1` / `2` / `3` | Reroll reel column |
| `P` | Pause menu |
| `C` | Codex |
| `S` | Shop |
| `Tab` / `Shift+Tab` | Move between Sign In / Sign Up fields |
| `Ctrl+V` | Paste into focused text field |
| `Esc` | Close emote picker / modal / cancel mode |

## Game Content (`love2d/`)
- **Modes:** Campaign (12 waves + Endless `W13+`), Infinite, Boss Rush (5 bosses), Daily Challenge, Local 2P Duel, Build Lab
- **Arenas:** 8 illustrated realms & world maps (10 nodes per arena map)
- **Roster:** 6 Commanders, 10 Base Units × 2 branches = 20 Evolutions, 8 Enemy Archetypes, 5 Bosses
- **Slot & Build Systems:** 8 Paylines, 12 Symbols (incl. `slag`, `curse`, `wild`), 10 Cores, 12 Relics, 10 Equipment, 6 Traits, 3 Elements, 8 Imprints, 6 Bonds, 6 Destiny Mods, 4 Fate Debt Pacts, 5 Rivals, 20 Synergies, 10 Achievements, 12-node Skill Tree
- **Extras:** Store (8 Heroes, 6 Swords, 6 paid Emotes / 10 total emotes, 8 Themes, 8 Currency Packs via server-verified Tebex checkout), Hero Forge, Health Bandage revive system, Battle Reports, 3 save slots with backup recovery
- **Cloud & Ops:** Supabase Auth + auto-sync (`https_loader.lua` using `https.dll` on Windows / `libhttps.so` on Android), Tebex server-verified checkout, Sentry error reporting, PostHog EU analytics, Wharf-based in-game update checker (`android` / `windows` channels)

## Repository Layout
- `love2d/` — Primary LÖVE2D 11.5 game source (shared by both Android & Windows builds)
- `.github/workflows/build-love2d-windows.yml` — Windows x64 `.exe` + static `/MT` `https.dll` build & LuaJIT smoke tests
- `.github/workflows/build-love2d-android.yml` — Signed Android APK build with `libhttps.so`
- `studio-site/` — Production Habar Studio website (`habarstudio.fun`, Vercel)
- `landing/` — Secondary static game, support and policy pages (Vercel-compatible)
- `admin/` — Private LongLast operations portal (`admin.habarstudio.fun`, Vercel)
- `love2d/src/core/game_balance.lua` — Remote, versioned balance and arena configuration with bundled offline defaults
- `supabase/migrations/20261231000500_remote_game_balance_controls.sql` — Versioned remote game-balance and map-control schema
- `supabase/` — Database schema & Edge Functions
- `js/`, `css/`, `index.html`, `tests/` — Legacy web/PWA build & JS tests

## Remote Game Balance

The private admin portal includes a Game Balance editor for 10 playable units, 8 enemy archetypes, 5 bosses, 8 arenas, and all 80 arena nodes. It supports global multipliers, combat formulas, arena enemy rosters, map layout, node types, route links, rewards, and boss assignments.

Published values are validated by the `habar-admin` Edge Function, written to `habar_game_control`, versioned, and added to the audit log. The public `habar-public-config` endpoint exposes only the public game configuration. It does not expose admin records or player data.

The LÖVE2D client fetches the published config over TLS during startup. When a config is unavailable or disabled, the client uses its bundled content and formulas. Existing combat sessions keep their current copied combat state. Updated map data and difficulty apply to newly generated waves and runs.

Multiplier fields are bounded from 0.50× to 2.00×. Map coordinates are bounded from 5 to 95. Starting wave values are bounded from 1 to 30. Node routes are validated against the node IDs of the same arena.

## Testing
```bash
# LÖVE2D / Lua 5.1 (primary game)
cd love2d
lua5.1 tests/run_tests.lua
lua5.1 tests/love_smoke.lua
luajit tests/balance_sim.lua

# Legacy web/JS build
node tests/ui_smoke.mjs
node tests/run_tests.mjs
node tests/balance_sim.mjs
```

## Support
- Website: https://habarstudio.fun
- Email: habarstudio@rediffmail.com
