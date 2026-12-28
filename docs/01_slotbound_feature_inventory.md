# Deliverable 1: Slotbound Feature Inventory

- **Reference title:** *Slotbound* (Steam App ID `4459590`, https://store.steampowered.com/app/4459590/Slotbound/)
- **Developer / Publisher:** Optima Arch (solo developer) — `OFFICIALLY DOCUMENTED` (Steam Store / SteamDB, accessed 2026-12-27)
- **Release timeline:** Free demo prior to launch; 1.0 release on November 12–13, 2026 (PC & macOS); post-launch patches continuing through late December 2026 — `OFFICIALLY DOCUMENTED` (SteamDB, Steam News, slotbound.net, accessed 2026-12-27)
- **Tech stack:** LÖVE (Love2D) framework + Lua — `INFERRED` (public community/engine listings cited in research brief and search results, accessed 2026-12-27)
- **Access limitation:** Direct play of *Slotbound* was not available in this Termux/Android environment. No claims are labeled `OBSERVED` from direct play; every entry below is strictly `OFFICIALLY DOCUMENTED`, `INFERRED` (including community-reported guides/videos/wikis), or `UNKNOWN`.

## Evidence Status Legend
- **OBSERVED:** Directly seen or tested in the running game (none in this phase).
- **OFFICIALLY DOCUMENTED:** Stated by the developer, official Steam store listing, SteamDB metadata, or official patch notes.
- **INFERRED:** Reasonable interpretation or community-reported behavior (guides, wikis, reviews, videos) not independently verified in-game.
- **UNKNOWN:** Not confirmed by accessible public sources.

---

## Feature Inventory Table

| # | Category | Feature | Evidence Status | Source & Date | Notes / Clean-Room Takeaway |
|---|---|---|---|---|---|
| 1 | Core Genre | Roguelite auto-battler / tower-defense hybrid with 3x3 slot machine recruitment | OFFICIALLY DOCUMENTED | Steam Store (`app/4459590`), checked 2026-12-27 | Core genre fusion to retain with original theme & rules |
| 2 | Slot Machine | 3x3 grid with 8 paylines (3 horizontal, 3 vertical, 2 diagonal) | INFERRED | Community guides (`playmods.net`, `ggguides.com`, YouTube guides), checked 2026-12-27 | 3 matching symbols along a payline summon the corresponding unit |
| 3 | Slot Machine | Nudge mechanic (manual reel/symbol adjustment after a spin) | INFERRED | `slotbound.net`, `playmods.net`, YouTube guides, checked 2026-12-27 | Exact charge cost, cooldown, and limits are `UNKNOWN` |
| 4 | Slot Machine | Rerolls & symbol manipulation via Cores (e.g., free reroll on whiff, cascading clears, symbol bans, X2 unit cost toggle) | INFERRED | `slotbound.net` Core guide, checked 2026-12-27 | Strong proof that Cores should modify *machine rules*, not just flat stats |
| 5 | Slot Machine | Exact internal reel weights, RNG seeding, and pity/bad-luck protection | UNKNOWN | Not disclosed publicly | Must be designed transparently from scratch in Fateforge |
| 6 | Units | Summoning fantasy units via matched symbols; standard vs. advanced variants (1 vs. 2 skill slots) | INFERRED | YouTube EV/mechanics guides, checked 2026-12-27 | Community reports ~85% standard / ~15% advanced (`INFERRED`, unverified sample) |
| 7 | Units | Absorption / feeding weaker or duplicate units into a primary carry | OFFICIALLY DOCUMENTED / INFERRED | Steam Store mentions absorbing units (`OFFICIALLY DOCUMENTED`); carry-feeding loop (`INFERRED`, Medium/YouTube) | Exact stat conversion formula is `UNKNOWN` |
| 8 | Units | Star levels, absorption level, and multi-stage class promotions / evolutions | INFERRED | Steam Community guides, `slotbound.fun`, checked 2026-12-27 | Exact branch count per unit family is `UNKNOWN` |
| 9 | Units | Imprints (skill slots filled by absorbing other units; randomized rarity tiers) | INFERRED | `slotbound.fun`, checked 2026-12-27 | Creates high build variety when paired with locking |
| 10 | Units | Manual Unit Lock toggle to prevent accidental absorption | OFFICIALLY DOCUMENTED | Steam patch notes / news, checked 2026-12-27 | Essential QoL to include in Fateforge from day one |
| 11 | Units | Faction affiliations and synergies unlocked via milestones/promotions | OFFICIALLY DOCUMENTED / INFERRED | Patch notes mention legendary unit faction swaps (`OFFICIALLY DOCUMENTED`); specific faction names/bonuses (`INFERRED`) | Avoid hardcoding factions; drive via data definitions |
| 12 | Modifiers | Cores (run-defining slot/economy rule modifiers) | OFFICIALLY DOCUMENTED | Steam Store & `slotbound.net`, checked 2026-12-27 | Keep Cores mechanically distinct from Relics & Equipment |
| 13 | Modifiers | Items (passive/active run bonuses and odd manipulation) | OFFICIALLY DOCUMENTED | Steam Store, checked 2026-12-27 | Exact stacking rules & item count are `UNKNOWN` |
| 14 | Modifiers | Mercenary contracts (with post-launch "Later" deferral button) | OFFICIALLY DOCUMENTED | Official patch notes (Dec 2026), checked 2026-12-27 | Exact contract mechanics are `UNKNOWN` |
| 15 | Combat | Battlefield positioning (tanks/frontline on right, ranged/healers on left) | INFERRED | `ggguides.com` & Steam guides, checked 2026-12-27 | Exact grid cell dimensions are `UNKNOWN` |
| 16 | Combat | Speed toggle up to x3 | OFFICIALLY DOCUMENTED | Steam patch notes (Endless Mode x3 speed optimization), checked 2026-12-27 | Important QoL for replayability; note late-game perf sensitivity |
| 17 | Combat | Exact damage formula (armor, crit, magic resist, status stacking) | UNKNOWN | Not disclosed publicly | Design deterministic fixed-step combat in Fateforge |
| 18 | Waves & Bosses | Judgment waves & milestone Boss waves (community cites Wave 5 & Wave 10 as instant-loss checks) | OFFICIALLY DOCUMENTED / INFERRED | Steam Store & patch notes mention Judgment/boss waves; Wave 5/10 rule from `ggguides.com` & Steam guides | Failing a Judgment/Boss wave ends the run immediately regardless of spare lives |
| 19 | Stages | Multiple stages/biomes (*Open Forest*, *Deep Cave*, *Wasteland*, *Lost Ruins*, *Crimson Hell*, *Split Space*) with hazards (e.g. Ruins mud puddles) | INFERRED | `slotbound.net` & Reddit, checked 2026-12-27 | Exact enemy pools and unlock requirements per stage are `UNKNOWN` |
| 20 | Modes | Campaign stages + Endless Mode with leaderboards | OFFICIALLY DOCUMENTED | Steam patch notes (Dec 2026), checked 2026-12-27 | Other modes (Boss Rush, Daily, Sandbox) are `UNKNOWN` |
| 21 | Economy | Gold/Coins for spins and purchases; Blue Essence for shop rerolls | INFERRED | YouTube guides & `slotbound.net`, checked 2026-12-27 | Exact income curve and shop price scaling are `UNKNOWN` |
| 22 | Meta-Progression | Permanent upgrade currency (*Originite*) & persistent unlock tree | INFERRED | `slotbound.fun`, Reddit, Steam guides, checked 2026-12-27 | In Fateforge, prefer *horizontal options* over mandatory flat-stat grinding |
| 23 | UX / Controls | Full native controller support, shortcut toggles, "Give Up" button with resource payout | OFFICIALLY DOCUMENTED | Steam Store / patch notes / controller listings, checked 2026-12-27 | Include Give Up + payout and keyboard/controller support |
| 24 | Platform / Perf | PC & macOS, 60 FPS target, low spec footprint (runs smoothly on Steam Deck though unrated) | OFFICIALLY DOCUMENTED / INFERRED | SteamDB (`OFFICIALLY DOCUMENTED`); Steam Deck performance via `xmodhub.com` (`INFERRED`) | Keep Fateforge lightweight & readable at multiple viewports |
| 25 | Visuals / Disclosure | Pixel-art visual style; developer discloses generative AI assistance for certain pre-rendered visuals/UI/promo | OFFICIALLY DOCUMENTED | Steam store / AI disclosure tracker (`aigamer.gg`), checked 2026-12-27 | Fateforge uses 100% original procedural/hand-authored visuals and tracks asset provenance |

---

## Key Unknowns & Proposed Tests (if legitimate demo/copy access is obtained)
1. Exact battlefield dimensions, unit cap, and targeting priority tie-breakers.
2. Exact slot machine symbol table, reel weights, and whether pity/bad-luck correction exists.
3. Exact absorption/imprint inheritance math (flat %, additive vs. multiplicative).
4. Exact armor/resistance mitigation formula and attack-speed caps.
5. Exact shop price scaling, wave gold rewards, and Blue Essence drop rules.
6. Whether seed/determinism is fixed per run or truly unseeded.
7. Exact boss phase triggers, telegraph durations, and counter-build behavior.
