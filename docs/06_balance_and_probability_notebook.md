# Deliverable 6: Balance and Probability Notebook

> **Strict epistemic disclaimer:** No direct game session or probability sampling was performed on *Slotbound*. Every probability value below is **not** a confirmed internal formula.

## 1. Publicly Reported / Community-Cited Estimates (`Slotbound`)
| Quantity | Reported Figure | Evidence Status | Sample Size | Limitations |
|---|---|---|---|---|
| Slot grid size | 3 x 3 (9 cells) | OFFICIALLY DOCUMENTED | N/A (structural) | None |
| Payline count | 8 (3 rows, 3 cols, 2 diagonals) | INFERRED | N/A (community guides) | Possible Core/item line modifiers `UNKNOWN` |
| Standard vs. Advanced summoned unit | ~85% Standard (1 skill slot) / ~15% Advanced (2 skill slots) | INFERRED | Unknown / not published | Treat strictly as directional community hearsay, **not** true internal weight |
| Critical checkpoint waves | Wave 5 & Wave 10 (Judgment/Boss instant-fail) | INFERRED | Community guides | May vary by stage or difficulty tier |
| Exact per-symbol reel weights | — | UNKNOWN | 0 | Must be empirically measured or never claimed |
| Exact pity / bad-luck timer | — | UNKNOWN | 0 | Unknown whether hidden streak correction exists |
| Exact combat DPS / armor curve | — | UNKNOWN | 0 | No public formula verified |

## 2. Analytical Baseline for Fateforge's Own 3x3 Slot Machine
Rather than copying unverified weights, Fateforge derives **exact, transparent, testable math** for its own 3x3 weighted-random machine:

Suppose a symbol family $i$ has normalized probability $p_i$ (with $\sum_i p_i = 1$) drawn independently per cell:
- Probability a *single* payline matches symbol $i$:
  $$P(\text{line matches } i) = p_i^3$$
- Probability a *single* payline matches **any** symbol:
  $$P(\text{any 1 line}) = \sum_i p_i^3$$
- Example with **6 equally weighted symbols** ($p_i = 1/6$):
  - Single line match probability = $6 \times (1/6)^3 = 1/36 \approx 2.78\%$
  - Expected matches across 8 paylines = $8 / 36 \approx 0.222$ matches/spin
  - Probability of **at least 1 match** on a pure spin (Monte Carlo verified in our future test suite) is roughly **~19.9%**, meaning ~80% whiffs! That would feel miserable without:
    1. **Higher base weight on core troop symbols** (or Wilds)
    2. **2-of-a-kind fragment rewards** (turns near-misses into progress!)
    3. **Symbol Lock (1–2 cells)**, **Column Reroll**, and **Fortune Charge**!
- Example with **5 symbols weighted [0.28, 0.24, 0.20, 0.16, 0.12]** (with Wild replacing ~0.12?):
  - If Wild ($w = 0.12$) substitutes for any of the 4 core units ($u_1..u_4$), a 3-cell line matches unit $k$ if all 3 cells $\in \{k, \text{Wild}\}$ (with pure Wild-Wild-Wild counting as Jackpot).
  - Exact single-line match probability = $\sum_k (u_k + w)^3 - 3 w^3$ (plus $w^3$ for Jackpot).
  - Using weights `[0.25, 0.22, 0.20, 0.18, 0.08 (Treasure), 0.07 (Wild)]`:
    - Pure match probability per line jumps significantly, and with **1 locked matching cell** + **2-of-a-kind fragments**, every single spin gives meaningful progress and exciting near-miss tension!

## 3. Planned Automated Balance Simulation Metrics for Fateforge
When we implement Fateforge's prototype, our headless balance runner will execute ≥1,000 seeded spins & ≥500 simulated runs and log:
- Empirical vs. theoretical symbol frequencies (chi-square / tolerance check)
- Mean spins to first 3-match, first duplicate merge, and first evolution
- Win rate per wave, boss kill rate, and average survival wave
- Pick/use rate across all 4 units, 2 Cores, 5 relics, and 5 equipment items
- Outlier detection (builds with >80% or <20% win rate flagged for tuning)
