# A2 investigation: overlap shapes crossing the component edge (2026-11-30)

**Question:** does ARTS miss area on real jobs because an `Existing Cut` / `Existing Disposition` shape crosses the component edge?

**Method:**
- Copied 8 drawings from W: into `Practice Job/Area Tables Test/` (not in git). **Nothing on W: was opened or run.**
- Pulled every area polyline out of each copy using AutoCAD's command-line console. No commands were run that change the drawings.
- For every component, compared:
  - **ARTS count**: existing shapes wholly inside the component + 0.5 m, counted at their full area (same rule as `arts-get-area-cuts`)
  - **True overlap**: the actual shared area, measured with polygon intersection
- All values are ground ha (÷ CSF²).

## Result per drawing

| Drawing | Existing shapes | ARTS vs true overlap |
|---|---|---|
| **23033 R2** | 15 cut, 1 disp | ❌ **Road Existing Cut: ARTS 0.328, true 0.394 → misses 0.066 ha.** One cut shape crosses the road edge, so its 655 m² inside the road is ignored. ⚠️ Road Existing Disp: ARTS 0.929, true 0.925 (+0.004 ha), because a shape 0.5 m over the edge is still counted in full. |
| 26099 (Plan A) | 4 cut, 1 disp | ✅ All shapes fully inside |
| 26164 (Plan C) | 6 cut | ✅ All shapes fully inside |
| 26335 | 1 cut, 5 disp | ✅ |
| 26345 | 1 cut, 1 disp | ✅ for A2, but the two shapes are **copies of the road and the pad**, not real existing linework (see [Layer Patterns.md](Layer%20Patterns.md), C8) |
| 23022 R9, 26133 R2, 26182 R3 | **none** | Nothing to check, because no existing linework is drawn |

**So A2 is real but not common:** 1 of the 5 drawings that have existing shapes, a **0.066 ha (0.16 ac)** error, plus a small over-count from the 0.5 m tolerance.

## Bigger findings along the way: tables that don't come from the linework

| Drawing | What the drawing has | What the issued table says | Meaning |
|---|---|---|---|
| **26099 (Plan A)** | One Existing Disposition shape of **0.190 ha** inside the pad; nothing on the road or borrow pit | Pad **2.890**, road **0.751** and borrow pit **0.790** all *Within Existing* | ARTS would print pad Within 0.190. The Disposition table was **typed by hand** (maybe the whole site is inside an existing disposition that isn't drawn). |
| **26182 R3 (sample extension)** | **No** Existing Cut / Disposition shapes at all. Stockpiles are drawn on the `Workspace` layer. | Within Existing 2.398, Existing Cut 2.855, rows named "Stockpile" | Both splits were **done by hand**. ARTS would call the stockpiles "TWS" and put 0 in every existing column. |
| **26164 (Plan C)** | Road **0.181**; **3 pad polylines** (3.959, 3.611, 3.612) and **two copies** of every workspace | Road **0.187** | The road changed after the table was made (stale, 0.006 ha). Duplicate shapes would be **double counted** if a drafter window-selects both sets. |
| 26164 | Pad Existing Cut 0.582 | 0.581 | Stale or rounding by 0.001 |

## Conclusions

1. **A2 happens** (23033). Fix it: warn when a shape crosses the edge and/or measure the true overlap instead of "wholly inside".
2. **A bigger problem than A2:** existing / within numbers are often **not drawn at all** and are typed by hand (26099, 26182). No routine can check them, because the linework isn't there.
3. **New issues for the list:**
   - Duplicate area polylines in one drawing → double counting risk (26164)
   - Components drawn on the wrong layer (stockpile on `Workspace`) → wrong row names (26182)
   - Tables left stale after edits (26164 road)
4. **Question for the drafters / Chase:** when the whole site is inside an existing disposition, should drafters **draw** the Existing Disposition shape? Then the tables and checks would work.
