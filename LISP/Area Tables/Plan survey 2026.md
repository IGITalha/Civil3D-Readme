# Area tables on real plans: survey of 2026 pad / well site jobs (2026-12-14)

Read only: page 1 of the final plan PDF in `W:\2026\<job>\PDF` (no prelims, check prints, D56, FNC or page 2s). The table text was read with a script and checked against the formulas below. Nothing in the job folders was changed.

**Jobs read (44):** 26011, 26012, 26013, 26015, 26019, 26020, 26021, 26045, 26046, 26050, 26051, 26052, 26053, 26054, 26070, 26072, 26077, 26091, 26095, 26096, 26097, 26099, 26100, 26103, 26104, 26105, 26133, 26134, 26137, 26138, 26139, 26140, 26158, 26167, 26169, 26248, 26265, 26266, 26298, 26318, 26328, 26336, 26337, 26338. About 38 read cleanly enough to check every table; on the others some table text was mixed with other text on the page.

## What the plans show

| # | Finding | Jobs |
|---|---|---|
| F1 | **Disposition total = Timber total** (Outside + Within = New + Existing) | every job with both tables (≈30) |
| F2 | **Area Required total = Disposition's pad + road rows** | all but one: 26265 (Disposition road 1.607, Area Required roads 1.622: a mistake on the plan) |
| F3 | **Upland / Wetland total = Area Required total** (pad + road only, no workspaces) | 36 of 37. **26104** is the exception: Upland / Wetland = Disposition total (workspaces included) |
| F4 | **Incidental total = Disposition total − Area Required total** (the workspace rows) | every job with an Incidental table (26020, 26021, 26045, 26050, 26051, 26053, 26077, 26091, 26096, 26097, 26099, 26100, 26104, 26137, 26138 …) |
| F5 | ~~Workspaces without an Incidental table~~ **Wrong (Talha, 2026-12-14):** every plan with workspaces has one; on these plans it sits off to the side and the text reader missed it. **Incidental lists each workspace on its own** (26095: TWS 0.090 + TWS 0.090); Disposition / Timber **add them up by type** (TWS 0.180). | 26095, 26103, 26133, 26140, 26266 |
| F6 | **Existing Cut is not always ≥ Within Existing**: an existing disposition isn't always cleared. Existing Cut > Within in 27 rows, equal in 40, **smaller in 7** | smaller: 26015, 26099, 26138, 26298, 26328 |
| F7 | **Total acres:** where "sum of the rows" and "total ha converted" differ, Area Required used the **sum** in 8 of 9 plans; Disposition / Timber totals were often **converted**. Today it's mixed. | sum: 26012, 26013, 26070, 26097, 26105, 26137, 26140, 26298 · converted: 26158 (AR), 26096, 26099, 26103 (Disp / Timber) |
| F8 | **Row acres from the unrounded ha** (what ARTS does) make a row's acres 0.01 off its own hectares | 26072, 26140, 26248, 26265, 26298 |
| F9 | **Rounding each part separately** makes columns 0.001 off: 26097 Outside rows 0.996, total 0.995; Within rows 2.819, total 2.820 | 26097 |
| F10 | **Extension** = new ground added to an existing pad. (Existing) = the pad inside the old lease (an existing disposition) = Within; (Extension) = the new part = Outside. Extension A, B … = extended more than once. Disposition shows it as one Pad Site row (26097) or two (26096). | 26096, 26097, 26167 |
| F11 | Area Required has a row per **road width** (incl. "Variable Width Access Road"); Disposition / Timber have **one** Access Road row | 26105, 26133, 26265 |
| F12 | Workspace rows seen: Log Deck (usually 0.180; 0.120 on 26095), Borrow Pit, TWS, Work Camp, Campsite, Push Out. ARTS has no layer for Work Camp / Campsite / Push Out | |
| F13 | Site name: "Pad Site" or "Well Site" | Well Site: the `… WS` plans (26015, 26019, 26104 …) |

## Formulas (proposal)

Each **row** = the pad, each road width, each workspace. From the drawing, per row, measure only:

- **A** = the row's area
- **W** = its overlap with existing dispositions
- **C** = its overlap with existing cut
- **Wt** = its overlap with wetland (pad and road rows only)

Each is rounded once to 0.001 ha. **Acres of any number = round2(ha × 2.4710538)**. **Every total = the sum of its rows** (ha and acres).

| Table | Rows | Formula |
|---|---|---|
| Disposition | every row (roads as one row) | Within = W, Outside = A − W |
| Timber Salvage | every row | Existing Cut = C, New Cut = A − C |
| Area Required | pad + one row per road width | Pad: if 0 < W < A → (Existing) = W, (Extension) = A − W; else Pad Site = A. Road: A per width + length |
| Upland / Wetland | Area Required total | Wetland = Σ Wt, Upland = AR total − Wetland |
| Incidental | **each workspace on its own** (not added up by type) | A |

Checks that must always hold: F1, F2, F3, F4.

## What the drafter draws (proposal, based on the layers that exist)

| Layer | What goes on it |
|---|---|
| `Prop-WS` | The **whole** pad, as one closed polyline (extension included) |
| `Prop-AR` | Each road, one closed polyline **per width** |
| `Areas Linework-Text and Centreline` | The width text inside each road (e.g. `20.00`, `Variable Width`) and the road centreline (length) |
| `Workspace`, `Workspace Log Deck`, `Workspace Borrow Pit`, `Workspace Bank Stabilization`, `Workspace Temp Industrial Access` | One closed polyline per workspace. **Missing layers** for Work Camp, Campsite, Push Out (names to decide) |
| `Areas Linework-Existing Disposition` | Every existing disposition (old lease, road) that the new areas overlap. Its overlap with the pad also gives the Existing / Extension split |
| `Areas Linework-Existing Cut` | Every already cleared area, drawn on its own (not assumed from the dispositions: F6) |
| `Areas Linework-Wetland` | The wetland polygons |

## Questions for Talha

1. **Upland / Wetland:** pad + road only (36 plans). 26104 also counts its Borrow Pit and Log Deck (2.496 + 0.792 + 0.180 = 3.468): a mistake?
2. ~~No Incidental table~~: answered, there always is one (F5).
3. ~~Extension~~: answered (F10).
4. **Layers for Work Camp, Campsite, Push Out:** ARTS has none. Which layer do drafters use today?
5. **26265:** Disposition road 1.607 vs Area Required roads 1.622: a mistake on the signed plan?

## Decided (2026-12-14, DECISIONS B13-B16)

- Template layers read from a copy of `Well Site.dwt` (not changed). Missing: `Areas Linework-Existing Cut`, `Areas Linework-Road Allowance`, and any layer for Work Camp / Campsite / Push Out / Stockpile.
- New layers: `Workspace Work Camp`, `Workspace Campsite`, `Workspace Push Out`, `Workspace Stockpile` (B13); `Areas Linework-Existing Cut`, `Areas Linework-Road Allowance` (B14). A command creates missing area layers; the template stays as it is.
- Upland / Wetland: pad + roads by default, tick to include workspaces (B15). Questions 1 and 4 above: decided.
