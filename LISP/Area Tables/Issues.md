# Area tables: all known issues (2026-11-30)

Every issue found so far: in the ARTS code, between the routines, in the process, and on real plans. The detail behind them is in [ARTS Review.md](ARTS%20Review.md), [Validation Rules.md](Validation%20Rules.md) and [Area Tables - Discovery.md](../Area%20Tables%20-%20Discovery.md).

Severity: 🔴 high · 🟠 medium · 🟡 low · ⚪ info

## A. Bugs in the ARTS routine

| # | Severity | Issue |
|---|---|---|
| A1 | 🔴 | **Esc or an error leaves almost all layers off.** ARTS turns every layer off at the start, and only turns them back on at the end. There's no error handler. ✅ **Fixed in our copy 2026-11-30** (`*error*` + `arts-restore-layers`). Console test with nothing selected: old ARTS left Survey/Wells/0 OFF, fixed ARTS restored them all. Not deployed to O: yet. |
| A2 | 🔴 | 🛠️ Warning built in our copy (proper fix = true overlap, S5). **Existing Cut / Existing Disposition shapes that cross the component edge are ignored without warning**, so Within Existing / Existing Cut come out too small. **Confirmed on 23033 R2: road Existing Cut misses 0.066 ha.** The 0.5 m tolerance also over-counts slightly (+0.004 ha). See [A2 Investigation.md](A2%20Investigation.md). |
| A3 | 🟠 | **The CSF warning repeats dozens of times** when the CSF property ≠ `USERR1` (once per polyline, in each of 3 passes) |
| A4 | 🟠 | **Polylines with arcs are traced roughly** and their corners get cut off, so a cut shape near a corner can be missed |
| A5 | 🟠 | 🛠️ Built in our copy: two widths → warning. **The road width comes from the first text found inside the road.** With two texts inside, the road lands in the wrong row. |
| A6 | 🟡 | Riser-only jobs (`Prop-Riser`, no `Prop-WS`) are treated as **pipeline** and ask for the pipeline standard |
| A7 | 🟡 | Tourmaline Pipeline timber table: the total row has **no "Total" label** and only totals the last column |
| A8 | 🟡 | **No check that the 3 tables agree.** The converted-vs-summed acre alerts are commented out. |
| A9 | 🟡 | Asks the site type every run. The "Select header" list has only one choice. Typo "Area Required **Timer** Salvage". |
| A10 | ⚪ | `CMDECHO` / `TILEMODE` are changed and never put back. The overlap search runs twice per polyline. |
| A11 | 🟠 | 🛠️ Built in our copy: asks to split Pad Site (Existing) / (New) when an old lease is inside the pad. Needs a Civil 3D test. **No extension support.** It makes one Pad Site row, so Pad Site (Existing) / (New) is split by hand. The old pad is already in the drawing on `Dids-Activities-Leases` (26182: 1.437 → table 1.436). See [Layer Patterns.md](Layer%20Patterns.md). |
| A12 | 🔴 | 🛠️ **Fix built in our copy (asks for the width, blank length + warning). Needs a Civil 3D test.** **Road width and length depend on a layer that is always empty.** ARTS reads the width text and centreline from `Areas Linework-Text and Centreline`, which has 0 objects in all 8 drawings checked. The real width labels are on `10-Text-Legal` / `Topo-Text`. If the drafter forgets the temporary text, the row is just "Access Road" with length `???`. Any `Areas Linework-*` text counts, and MTEXT format codes break the row name. |
| A13 | 🟠 | 🛠️ ARTS side built (`Workspace Stockpile` → "Stockpile"); the layer still needs adding to the template. **No stockpile layer.** Stockpiles are drawn on `Workspace`, so ARTS calls them TWS. |
| A14 | 🟠 | **Doesn't use the Dids layers.** `Dids-Activities-Leases/RW/Other` already hold the existing dispositions. On 26182 they reproduce Pad Within 1.617 and Stockpile Within 0.022 to ±0.001. |

## B. The routines disagree with each other

| # | Issue |
|---|---|
| B1 | **ARTS and AWUW round acres differently.** ARTS converts unrounded ha and takes total acres from the converted total ha. AWUW converts rounded ha and adds the row acres. The same 4.146 ha can show 10.24 in one table and 10.25 in another. |
| B2 | **DAREA doesn't apply CSF.** Its areas are grid, not ground. |
| B3 | **No routine checks across tables** (Area Required ↔ Upland/Wetland ↔ Disposition ↔ Timber ↔ Incidental Activities). See rules F1–F8 in Validation Rules. |

## C. Process problems

| # | Issue |
|---|---|
| C1 | **Values never update.** Editing a polyline after ARTS leaves the tables silently out of date. |
| C2 | **Tables get exploded or typed over**, so nothing can re-check them as tables |
| C3 | **Acres get adjusted by hand** to force totals to match across tables, instead of allowing ±0.01 for rounding |
| C5 | **Existing linework often isn't drawn**, so Within Existing / Existing Cut are typed by hand (26099, 26182 R3). Nothing can check them. |
| C6 | **Old design copies left in the drawing** (26164: 3 pad outlines and 2 sets of workspaces, placed about 1 km and 40 km apart). They double-count only if a selection takes in both. The fixed ARTS warns when more than one `Prop-WS` is selected. |
| C7 | **Components on the wrong layer** (26182: stockpiles on `Workspace`) → ARTS names them "TWS", so the rows get renamed by hand |
| C8 | **Existing layers hold copies of components.** 26345: `Existing Disposition` = exact copy of the road, `Existing Cut` = exact copy of the pad. ARTS would print the wrong numbers; the table was typed from the Dids layers. |
| C9 | **Plans inside an existing disposition** (footprint / licensing, 26099): the whole site is Within Existing, but the disposition isn't drawn or in the Dids data |
| C4 | Per-width access road rows come from temporary polylines that get deleted, so they can't be re-checked later |

## D. Found on real plans

| Plan | Issue |
|---|---|
| Sample (extension) | Disposition Pad Outside **6.26 ac** is impossible: 2.536 ha always gives 6.27 |
| Sample | Within Existing total 5.92 = sum of the rows; ARTS would print 5.93 |
| Plan A (pad 2.890) | Timber Existing Cut total **0.63**: the rows add to 0.62 and 0.252 ha → 0.62. Looks bumped so Timber acres equal Disposition's 10.95. |
| Plan A | Timber New Cut total 10.32 = sum of rows; ARTS would print 10.33 |
| Plan C (pad 3.959) | Upland **9.10 / 10.24**: AWUW would print 9.11 / 10.25. Looks edited to match Area Required's 10.24. |
| Plan C | Disposition acres 12.63 vs Timber 10.62 + 2.02 = 12.64 (rounding only) |
| 26133 | TWS 0.360 vs 0.361 measured; IA3 0.180 vs 0.181; total acres 12.56 vs 12.57 (stale values) |
| 26345 | Timber acres 8.57 vs 8.56; the existing-cut linework no longer matches the table |
| 23022 | Extension (0.609) counted as within existing; Prop-WS measures 3.808 vs 3.809 |

All **hectare** cross-table checks (F1–F8) pass on the Sample, Plan A and Plan C. The problems are in acres, and in values that went stale.

## E. Questions for Chase

1. **Total acres:** add the row acres, or convert the total ha? (Fixes B1 and C3.)
2. Does **Pad Site (Existing)** mean the client's old pad?
3. 23022: is the extension correctly "within existing" (it sits on another disposition), or is it wrong?
4. Can we add a `Workspace Stockpile` layer to the template?
5. Can Within Existing be filled from the Dids layers by default, with the drafter checking it?

## Suggested order

1. **A1**: always turn the layers back on
2. **A12**: find the road width / length or ask for it (quick win, see S1/S2 in Layer Patterns)
3. **B1**: one acre rule in ARTS and AWUW (after question 1)
4. **A2 + A11 + A14**: true-overlap code, then extension mode and Within Existing from Dids
5. **B3**: the cross-table checks (start of the `ATC` checker)
6. A13 (after Chase OKs the layer), A3, then the low items
