# Deliverable 5: Progression and Economy Map

```mermaid
flowchart LR
    subgraph InRun["In-Run Economy (Temporary)"]
        Wave["Wave Clear Rewards"] --> Gold["Gold / Coins"]
        Wave --> Essence["Blue Essence"]
        Gold -->|"Spend"| Spin["3x3 Slot Spins"]
        Gold -->|"Purchase"| ShopItems["Shop Items & Cores"]
        Essence -->|"Reroll"| ShopPool["Shop / Core Offer Rerolls"]
        Spin --> Units["Units (Raw Material)"]
        Units -->|"Absorb / Feed"| Carry["Hyper-Carry Unit(s)"]
        Carry -->|"Thresholds"| Evo["Class Promotions & Factions"]
        Carry -->|"Combat Power"| Wave
    end

    subgraph Meta["Between-Run Economy (Persistent)"]
        RunEnd["Victory / Defeat / Give Up"] --> Originite["Originite (Red Crystals)"]
        Originite --> Tree["Permanent Upgrade Tree"]
        Tree -->|"Unlocks"| NewContent["New Units, Cores, Buffs"]
        NewContent -->|"Expands Pool"| Spin
    end
```

## Currency & Progression Breakdown
| Currency / Layer | Scope | Primary Sources | Primary Sinks | Risk-Reward Tension | Evidence Status |
|---|---|---|---|---|---|
| **Gold / Coins** | Single run | Clearing waves, Core effects (e.g. banking unused spins) | Slot spins, Cores, items | Over-spinning drains boss-wave shop budget | INFERRED |
| **Blue Essence** | Single run | Wave/run rewards (`UNKNOWN` exact drop formula) | Shop rerolls to fish key Cores/items | Spend now vs. save for critical late-game Core | INFERRED |
| **Units (as resource)** | Single run | 3x3 slot machine paylines | Fielded army OR absorbed fodder for carry | Board width vs. tall hyper-carry scaling | OFFICIALLY DOCUMENTED (absorption) / INFERRED (meta strategy) |
| **Originite** | Permanent | Victory, defeat, Give Up payout | Permanent upgrade tree | Grinding tree unlocks vs. skill-based early clears | INFERRED |

## Core Economic Insight for Fateforge
- *Slotbound*'s player community emphasizes **spin discipline**: the slot machine supplies raw material, while **economy pacing + carry consolidation + Core rule-bending** win runs.
- In **Fateforge**, we will **avoid mandatory flat-stat meta grinding** (per Section 10.2 of the brief). Meta unlocks should introduce *new Commanders, unit families, machine configurations, relic pools, and game modes*, keeping Skill + Build Synergy viable from Run 1.
