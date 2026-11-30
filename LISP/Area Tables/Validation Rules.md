# Area table validation rules (2026-11-30)

The four page 1 tables measure **the same pieces of land from different angles**, so their numbers have to tie together. These rules come from the user's highlighted plans (3 plans) and hold on all of them.

| Table | Looks at the land as… | Includes incidental activities? |
|---|---|---|
| Area Required | The disposition being applied for (site and road, existing + new pad when it's an extension) | **No, never** |
| Disposition Areas | New land vs already inside an existing disposition | Yes |
| Timber Salvage | Trees to cut vs already cleared | Yes |
| Incidental Activities | Each temporary workspace on its own | Only them |

## Rules (hectares must match exactly)

| # | Rule | Formula |
|---|---|---|
| F1 | Every column total = sum of its rows | Σ rows = Total (ha, and length) |
| F2 | **Site** is the same size in every table | Σ AR pad rows (Existing + New) = Disp Out + Within = Timber New + Existing |
| F3 | **Access road** is the same size in every table | Σ AR road rows (all widths) = Disp Out + Within = Timber New + Existing |
| F4 | **Each incidental activity type** is the same size in every table | Σ IA hectares of that type (e.g. IA1 + IA4 for TWS) = Disp Out + Within = Timber New + Existing |
| F5 | **Grand total** | Disp (Out + Within) = Timber (New + Existing) = **AR total + IA total** |
| F6 | Extension | AR Pad (Existing) ≤ Disp Pad Within Existing. The old pad is always an existing disposition. |
| F8 | **Upland / Wetland** (no incidental activities, like Area Required) | Upland + Wetland = Total = **AR total**. Plan C: 3.685 + 0.461 = 4.146 = AR 4.146 ✅ |
| F7 | Acres | each acre value = its ha × 2.4710538, rounded to 0.01 (allow ±0.01; see below) |

## Proof on the three plans

| Check | Plan A (pad 2.890) | Plan B (sample, extension) | Plan C (pad 3.959) |
|---|---|---|---|
| F2 Site | 2.890 = 0 + 2.890 = 2.838 + 0.052 ✅ | 1.436 + 2.717 = 4.153 = 2.536 + 1.617 = 2.481 + 1.672 ✅ | 3.959 = 3.959 + 0 = 3.378 + 0.581 ✅ |
| F3 Road | 0.751 = 0 + 0.751 = 0.551 + 0.200 ✅ | 0.730 + 0.513 = 1.243 = 0.484 + 0.759 = 0.388 + 0.855 ✅ | 0.187 = 0.187 + 0 = 0.187 + 0 ✅ |
| F4 IAs | Borrow Pit IA1 0.790 = 0 + 0.790 = 0.790 + 0 ✅ | TWS 0.126 + 0.114, Stockpile 0.363 + 0.403, Borrow 0.791, Log 0.180 all ✅ | Borrow IA1 0.790 = 0.725 + 0.065 ✅; Log IA2 0.180 = 0.006 + 0.174 ✅ |
| F5 Grand | 3.641 + 0.790 = **4.431** = 0 + 4.431 = 4.179 + 0.252 ✅ | 5.396 + 1.977 = **7.373** = 4.975 + 2.398 = 4.518 + 2.855 ✅ | 4.146 + 0.970 = **5.116** = 5.116 + 0 = 4.296 + 0.820 ✅ |
| F6 | — | 1.436 ≤ 1.617 ✅ | — |

Plan A's Borrow Pit is **within** an existing disposition but still **new cut**. The two questions really are independent.

## Acres: what the plans actually do

- **Total acres = sum of the row acres** on all three plans, e.g. Plan A Timber New 7.01 + 1.36 + 1.95 = **10.32**, where 4.179 ha converted would be 10.33. ARTS converts the total ha instead, so the issued tables don't match what ARTS prints. **Confirm the convention with Chase.**
- Because each row is rounded, **acre totals can differ by 0.01 between tables** (Plan C: Disposition 12.63 vs Timber 10.62 + 2.02 = 12.64). That's rounding, not an error.
- Plan A Timber Existing Cut total shows **0.63**, but its rows add to 0.62 and 0.252 ha converts to 0.62. It looks hand-adjusted so that Timber's acres (10.32 + 0.63) equal Disposition's 10.95. **Don't fudge rows to force acre totals to agree.** Check hectares strictly and allow ±0.01 on acres.
- **Plan C Upland 9.10 ac**: AWUW converts the *rounded* ha (3.685 → 9.11) and totals acres by adding the rows (9.11 + 1.14 = 10.25). The plan shows 9.10 / 10.24, which looks hand-adjusted so the total equals AR's 10.24. Same pattern as Plan A's 0.63.
- **The routines don't agree on acres.** ARTS converts unrounded ha and takes total acres from the converted total. AWUW converts rounded ha and adds the rows. Pick one rule (ask Chase) and use it in both.
- Borderline rows (Plan C Log Deck 0.006 → 0.02, Pad Existing Cut 0.581 → 1.43) can be correct if the unrounded ha sat on the rounding edge. Only the drawing can confirm them.

## What the checker (ATC) should do

1. Read the 4 tables.
2. Run F1–F6 on **hectares**, which must match to 0.001.
3. Run F7 on acres with a ±0.01 tolerance, and flag totals that are neither the sum of the rows nor the converted ha.
4. Then compare to the polylines in the drawing (G-checks in the discovery doc).
