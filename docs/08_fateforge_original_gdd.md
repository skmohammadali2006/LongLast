# Deliverable 8: FATEFORGE — Original Game Design Proposal

- **Working Title:** *FATEFORGE* (subject to trademark/domain/Steam availability check)
- **Tagline:** *Forge an army. Manipulate fate. Survive the impossible.*
- **Clean-Room Distinction:** *Fateforge* shares only broad genre DNA (roguelite + 3x3 slot recruitment + auto-battler defense). All lore, visual identity, unit families, enemies, bosses, Cores, relics, equipment, currency, tactical systems, UI layout, audio, and code are 100% original.

---

## 1. Original Identity & Differentiation vs. *Slotbound*
| Pillar | *Slotbound* (Reference) | *FATEFORGE* (Original Design) |
|---|---|---|
| **Theme & Lore** | Fantasy/mercenary factions | Ancient fate-forging clockwork machine discovered in a fractured world; Commander vs. the entity governing the Forge |
| **Battlefield** | Right=frontline / Left=backline (`INFERRED`) | **5x3 tactical cell grid** with explicit front/mid/back rows, adjacency bonuses, and biome tile hazards |
| **Slot Agency** | Spins + Nudge + Core modifiers | **Symbol Lock (up to 2 cells)**, **Column Reroll**, **Probability Lens**, **Fortune Charge**, **Overclock** (higher odds ↔ tougher next wave), **Wild Conversion** |
| **Near-Miss Value** | 3-match summons; otherwise whiff/nudge | **2-of-a-kind Fragments** convert near-misses into shards toward guaranteed unit summons or upgrades |
| **Tactical Commands** | Mostly pure auto-battle (`INFERRED`) | Lightweight **Commander Orders** (*Focus Fire*, *Hold Formation*, *Aggressive*, *Protect*) without turning into RTS micro |
| **Unique Long-Term Systems** *(post-prototype roadmap)* | Originite tree + Endless | **Branching World Map**, **Fate Debt**, **Unit Bonding**, **Destiny Engine**, **Rival Commanders**, **Daily Challenge**, **Build Laboratory** |

---

## 2. Prototype Scope (Milestone 1 — Build & Verify First!)
Per Section 14 & Section 17 of the brief, **do not build everything at once**. Milestone 1 implements **one complete, fun, balanced, reproducible run**:

### Core Loop
1. **Main Menu** (Play, Continue, How to Play, Seed input, Sound toggle)
2. **Prepare Phase** (Inspect next wave & boss telegraph, toggle Symbol Lock / Overclock, manage army on 5x3 grid, equip items, absorb/evolve units)
3. **3x3 Fate Machine** (8 paylines: 3 rows, 3 cols, 2 diagonals; seeded RNG; Probability Lens; 2-of-a-kind Fragments; Fortune Charge; Column Reroll; Overclock)
4. **Deterministic Auto-Battle Combat** (fixed timestep `dt = 0.05s`, 1x / 2x / 3x speed, Commander Orders: *Balanced / Aggressive / Hold / Focus*)
5. **Post-Wave Reward / Forge Shop** (choose 1 of 3 rewards: Core, Relic, Equipment, Shard Bundle, or Free Reroll Charge)
6. **Victory / Defeat Run Summary** (run seed, stats, units built, play again / export seed)

### Prototype Content (Exact Counts from Brief Section 14)
- **1 Biome:** *Ashen Sanctum* (clean slate-stone & molten-brass aesthetic)
- **1 Commander:** *The Forgemaster* (balanced starter; +1 starting Reroll charge)
- **4 Basic Units** (each with **2 distinct evolution branches** = 8 total evolutions, reachable via absorption/fragments or Lv.2 milestone!):
  1. **Vanguard** *(Warrior / Frontline)* → **Bulwark Paladin** (shield + ally heal) **OR** **Rift Berserker** (high crit + bleed + attack speed)
  2. **Ironclad** *(Guardian / Tank)* → **Aegis Sentinel** (heavy armor + taunt aura) **OR** **Thorn Bastion** (reflects damage + armor shred)
  3. **Skirmisher** *(Archer / Ranged)* → **Storm Archer** (multi-shot / crit burst) **OR** **Venom Stalker** (poison stacks + anti-armor)
  4. **Arcanist** *(Mage / Magic & Support)* → **Sunweaver** (burst heal + haste aura) **OR** **Pyromancer** (AoE burn + magic shred)
- **Slot Symbols (6 families):** Vanguard, Ironclad, Skirmisher, Arcanist, **Aether Wild** (substitutes any unit; 3x Wild = **Jackpot**: +60 Gold, +1 Reroll, summons random rare-boosted unit!), **Treasure Shard** (2x = +12 Gold, 3x = +40 Gold + 1 Reroll)
- **3 Enemy Archetypes:**
  1. **Ash Crawler** *(Swarmer)* — fast, low HP, spawns in packs
  2. **Obsidian Guard** *(Shieldbearer)* — high armor, protects backline; weak to magic/poison
  3. **Cinder Bolt** *(Archer)* — ranged attacker targeting rear/mid units
- **1 Boss (Wave 5 Mini-check Elite & Wave 8 Boss Finale — or Wave 6 Finale for snappy 5-min test runs!):**
  - **The Gatebreaker** — Phase 1: *Telegraphed Cleave* (marks front row tiles 1.5s before slamming & pushing units back). Phase 2 (<50% HP): *Enraged Bulwark* (gains temporary shield + summons Ash Crawlers; telegraphed AoE slam).
- **2 Cores (Rule-changers):**
  1. **Echo Core** — Once per spin, a 3-match triggers a bonus 1-unit fragment burst and 35% chance to echo +1 extra unit!
  2. **Forge Core** — Duplicate unit matches grant +15 Gold & +1 Forge Shard; absorbing units yields +30% extra stats!
- **5 Relics (Run Passives):**
  1. *Ember Sigil* — +15% Attack to all allies
  2. *Brass Clock* — +1 Reroll charge every 2 waves
  3. *Whetstone* — +12% Crit Chance, +0.25x Crit Damage
  4. *Lifeblood Vial* — Allies heal 15% max HP after each wave (and +10% max HP)
  5. *Lucky Gear* — Fortune Charge fills 40% faster
- **5 Equipment Items (Equip to 1 Unit):**
  1. *Flame Blade* — Attacks apply Burn (damage over time)
  2. *Runed Buckler* — +20 Armor & -12% incoming damage
  3. *Phantom Cloak* — 18% Dodge chance
  4. *Berserker Signet* — +35% Attack while below 50% HP
  5. *Aether Prism* — +25% Attack Speed & +30% Energy gain (faster abilities)

---

## 3. Clean Modular Architecture
Every module has a single responsibility and zero hardwired monoliths:
- `rng_service` — Seeded PRNG (Mulberry32 / split streams: `slot`, `combat`, `rewards`, `enemies`) for 100% reproducible runs.
- `data_registry` — JSON/data-driven definitions + startup validation (missing IDs, duplicate keys, invalid refs).
- `slot_engine` — Weighted reel rolls, Lock mask, Column Reroll, Wild Conversion, Overclock, Fortune Charge, Probability Lens calculation.
- `payline_evaluator` — Evaluates configurable 8 paylines (3-match, Wild substitution, Jackpot, 2-of-a-kind Fragments).
- `unit_factory` — Creates unit instances from definitions, applies stats/traits/equipment/evolutions.
- `evolution_system` — Handles Locking, Absorption/Sacrifice preview & commit, branching Evolution selection.
- `targeting_system` — Role & Commander Order aware targeting (closest, lowest HP, focused target, rear sniper).
- `combat_engine` — Deterministic fixed-timestep simulation (`0.05s` ticks), cooldowns, crits, armor/resist mitigation, dodge, burn/poison, shields, healing, pushback, telegraphed boss slams.
- `enemy_director` — Builds escalating waves & Gatebreaker boss phases.
- `economy_manager` — Gold, Rerolls, Fragments, Overclock debt modifier, prices.
- `reward_manager` — Generates deduplicated 3-choice rewards & Forge shop offers using `rewards` RNG stream.
- `save_manager` — Versioned local save (`schemaVersion: 1`), autosave on safe state transitions, integrity check + backup.
- `run_manager` / `game_state_manager` — Clean FSM (`MENU → PREP → SPIN → COMBAT → REWARD → VICTORY/DEFEAT`).
- `audio_manager` — Lightweight procedural Web Audio synthesizer (spins, match chimes, crits, boss telegraph horn, victory fanfare) with mute toggle.

---

## 4. Automated Test & Verification Plan
- **Unit tests:** RNG determinism, weighted distribution tolerance, payline evaluator (3-match, Wilds, Jackpot, 2-match fragments), lock mask, column reroll, absorption & evolution math, combat armor/crit/burn/poison/dodge/pushback, boss phase switch, reward deduplication, save/load round-trip & corruption recovery.
- **Balance simulation:** Headless 500-run Monte Carlo bot checking win rate per wave, spin-to-match averages, Gatebreaker clear rate, and item/unit balance.
- **Playtest checkpoint:** Run the complete game loop from Main Menu → Wave 1 → Gatebreaker Finale → Victory/Defeat → Retry.
