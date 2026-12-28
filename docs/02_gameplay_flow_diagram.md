# Deliverable 2: Slotbound Gameplay Flow Diagram (Black-Box Model)

> Evidence note: Derived from public store descriptions, patch notes, community guides, and walkthrough summaries (accessed 2026-12-27). Direct play was unavailable; transitions whose exact preconditions or UI paths are unconfirmed are flagged.

```mermaid
flowchart TD
    A["Main Menu (Play / Meta Tree / Settings)"] --> B["Stage & Difficulty Selection"]
    B --> C["Start Run (Initial Army & Resources)"]
    C --> D["Preparation Phase"]
    D --> E{"Player Actions Before Wave"}
    E -->|"Spend Gold"| F["Spin 3x3 Slot Machine (8 Paylines)"]
    F --> G{"Winning Line?"}
    G -->|"No"| H["Optional Nudge / Reroll (Core-Modified)"]
    H --> G
    G -->|"Yes"| I["Summon Unit (Std or Adv Variant)"]
    I --> J{"Army Cap Reached?"}
    J -->|"Yes"| K["Lock Carry & Absorb Fodder (Stats / Imprints)"]
    J -->|"No"| L["Place Unit on Battlefield"]
    K --> D
    L --> D
    E -->|"Position / Manage"| M["Reorder Frontline vs. Backline / Lock Units"]
    M --> D
    E -->|"Commit"| N["Combat Phase (Auto-Battle, 1x-3x Speed)"]
    N --> O{"Wave Outcome"}
    O -->|"Cleared"| P["Wave Reward / Gold / Optional Shop (Blue Essence Reroll)"]
    P --> Q{"Final Stage Boss Cleared?"}
    Q -->|"No"| D
    Q -->|"Yes"| R["Victory! Award Meta-Currency (Originite) / Endless Option"]
    O -->|"Standard Wave Failed"| S{"Lives Remaining?"}
    S -->|"Yes"| T["Lose Life / Recover"]
    T --> D
    S -->|"No"| U["Defeat! Award Earned Meta-Currency"]
    O -->|"Judgment or Boss Wave Failed"| U
    R --> V["Run Results & Meta Upgrade Tree"]
    U --> V
    V --> A
```

## Phase-by-Phase Evidence Summary
1. **Menu → Stage Select → Run Start:** `INFERRED` (guides reference stages such as *Open Forest* and *Lost Ruins*, plus difficulty tiers).
2. **Preparation → Spin → Summon/Absorb/Position:** `OFFICIALLY DOCUMENTED` (core loop summary & lock toggle) / `INFERRED` (8 paylines, nudge, carry feeding, right=front/left=back).
3. **Combat (Auto-Battle, speed toggle):** `OFFICIALLY DOCUMENTED` (x3 speed noted in patch notes) / `UNKNOWN` (exact tick model & damage rules).
4. **Judgment / Boss Instant-Fail Check:** `OFFICIALLY DOCUMENTED` (existence of Judgment/boss waves) / `INFERRED` (Wave 5 & 10 instant-loss rule from guides).
5. **Post-Wave Shop & Blue Essence Rerolls:** `INFERRED` (YouTube & wiki guides).
6. **Give Up → Early Payout:** `OFFICIALLY DOCUMENTED` (Dec 2026 patch notes).
7. **Run End → Permanent Currency (Originite) → Unlock Tree:** `INFERRED` (`slotbound.fun`, Reddit).
