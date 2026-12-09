# Page 1 Full Automation: Investigation

**Goal:** find out what wellsite drawings really contain, so page 1 can be filled with as little help from the drafter as possible.

**How we work:** Talha runs a short command in Civil 3D. We look at the result together and write down what we found here.

Raw output files go in `raw/`. They are never pushed, because they come from client drawings.

## What we look at

| Area | Question | Status |
|---|---|---|
| Layers | Which layers exist, what is on them, which ones are always used? | Not started |
| Blocks | Which blocks and symbols are used (wellheads, BH, section marks)? | Not started |
| Symbology | Colours, styles and states that tell us what an object means | Not started |
| Data in | How is data brought in (survey, AER, MSCalc, XREFs, Civil 3D objects)? | Started 2026-12-04 |
| Dependencies | Which routines and templates rely on which layers and blocks? | Not started |

## Findings

### Data in: the company database (2026-12-04)

Existing wells are brought into the drawing from the company **PostGIS** database. This is how Talha does it:

1. `MAPWSPACE` → Data → Connect to Data → **PostgreSQL** → log in.
2. Server `192.168.33.5`, database `postgis20` (connection `PostgreSQL_1`).
3. Tick the tables you need, then **Add to Map** (or **Add to Map with Query** to pick an area).

| What we saw | Detail |
|---|---|
| Well tables | `well_bore`, `surface_hole`, `production_string` (+ `_geometry`, `_configuration`), `pipelines_bc`, `trapper_boundaries` |
| Other schemas | `location_tracking`, `maintenance` |
| Stored in | LL83 (lat/long). The drawing is UTM83-11, so Map converts it. |

**Same database as SearchRequestAutomation.** That project already reads `postgis20` without Civil 3D: Python (`psycopg`) for queries, FDO Toolbox (`FdoCmd`) to write SDF files. It also has the township grid as shapes: `igi.ats_quarter`, `ats_section`, `ats_lsd`, `ats_township`. See its `docs/explore/dids-export.md`.

- Well tables are in schema **`ihs`** (e.g. `ihs.well_bore`, `ihs.surface_hole`).
- **New** drill paths are calculated by the **Calcer**. Out of scope for this part.

### Data in: the drafters' steps (Talha, 2026-12-07)

1. **Which tables:** it depends on the job. All of it, DIDS included, comes from `postgis20`. **The tool must let the drafter choose the tables.**
2. **Area:** Add to Map **with Query**, a rectangle; they take whatever touches the rectangle.
3. **Into the drawing:** they save the data as **SDF**, then bring the SDF in.
   - If the table has a **profile**, they apply it. DIDS has one; after that they run **`DIDSLAYERS`**.
   - If there is no profile, they use something like **"create object data"** (Talha isn't sure of the exact name).

**`DIDSLAYERS`** (in `Integrated Geomatics-2026.lsp` on `O:`; read 2026-12-07). It moves every object from the disposition-type layers onto three layers:

| To layer | From layers (disposition type codes) |
|---|---|
| `Dids-Activities-Leases` | EZE EAS PEZ ISP LOC DLO PLC MLL DML PML MSL DMS PMS PIL DPI PPI REA PRA REC PRL SMC SME PSL SML PSM VCE RVC RML FRD RRD RDS RSC |
| `Dids-Activities-RW` | PLA DPL PPA ROE PRE ROW PRD |
| `Dids-Activities-Other` | CNC CNT CUP DHR DRS FDL FDS FGA FGL GRL PGL GRP PGP GRR HRS KRS MLP PMP MTS PHP PLS PRS PSH PNT |

Types not in the lists stay on their own layer. **Not confirmed yet:** that the DIDS profile is what puts each disposition on a layer named after its type code (that's what the routine expects).

### The township and the PLSR (Talha, 2026-12-07)

- **`TWP`** opens the **A.T.S. 4.1 Twp Builder** window (from an existing company DLL, not ours): Township, Range, Meridian, **UNSURVEYED TERRITORY** tick box, annotative scale, then **Draw!**. One township per draw.
- Drafters decide surveyed/unsurveyed from the **PLSR**: `W:\<year>\<job>\Job Info\Titles\`, the latest one. The PLSR is the most reliable, cleanest source.
- The PLSR's **Municipal District / County** goes in the drawing property **`County`** (placeholder "County or Municipal District"), e.g. GREENVIEW NO. 16.

**What the PLSR XML holds** (checked 2026-12-07 on all 2025 and 2026 job folders, read only):

| | |
|---|---|
| Files | `<job> PLSR <date>.XML` next to the PDF; often several per job. **Latest = `ReportRunDate` inside the XML** (file names vary: `II`, different date formats). |
| Coverage | 334 of 1,100 job folders have a PLSR XML. Without one: registry, then the drafter. |
| Land | `RequestedLand/LandId` = `W6-07-061-06-SE` (Mer-Rge-Twp-Sec-Quarter) with `SurveyStatus`: Unsurveyed 887, Surveyed 102, Partly Surveyed 6 quarters. |
| Townships per job | 1: 286 jobs, 2: 38, 3: 7, 4: 2 |
| Municipality | `GeoAdminArea` with Name `MUNICIPAL DISTRICT` or `COUNTY`; the value is in `AreaName`: GREENVIEW NO. 16 (283 jobs), YELLOWHEAD COUNTY, BRAZEAU COUNTY, COUNTY OF LEDUC… 7 jobs touch two. |

SearchRequestAutomation buys these PLSRs and already parses them (`parsers/plsr_xml.py`).

**Open questions**
- ~~Where does the operator name come from?~~ The SharePoint Project Registry (Firm). Built as `JOBINFO`, see [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup).
- ~~Which tables do you tick for a wellsite job, and how do you limit them to the pad (query area)?~~ Drafter's choice; a rectangle (see above).
- ~~Does the data go in as live Map layers, or is it exported/imported?~~ Saved as SDF, then brought in (see above).
- ~~What is a "profile", and where are the profile files kept?~~ A `MAPIMPORT` import profile: `O:\IGI\Cad Support\Template\Import Profiles\DIDS All.ipf` (layer = `disp_type`, every column → object data table `dids`, closed polylines, UTM83-11). Found 2026-12-07 in SearchRequestAutomation `docs/explore/dids-export.md`, which has the drafters' full DIDS steps.
- **Already exists:** SearchRequestAutomation writes `Job Info\Shapes\dids.sdf` (+ `crownlandreservations.sdf`) straight from Postgres, 200 m around the search quarters: 221 of 600 job folders in 2026 have one. Drafters' Shapes folders also hold other tables (`surface_hole`, `bottom_hole`, `pipelines`, `residences`, `altalis_hydro_polygon`, `grizzly_bear_zone`…).
- ~~What does "DIDS ALL" do?~~ It's `DIDSLAYERS` (see above).
- What exactly is the "create object data" step?
- **2026-12-08:** DIDS from the database tested in Civil 3D: works. `JOBINFO` now lists **every data set** (222 map tables; backups hidden); each goes on its import profile's layer, or a layer named after the table. Before that, `JOBINFO` could bring DIDS in straight from `postgis20` the way the profile does (layer = `disp_type`, object data `dids`, then `DIDSLAYERS`). See the DIDS section of the [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup) README.
## Ideas for the standard

(New layers, blocks or rules we might need. Each one is listed with the reason for it.)

**Proposal (2026-12-04, not decided):** split layers into two kinds.
- **Data layers:** written only by tools (Calcer, database import, routines), locked for drafters. Routines read only these. *Why: routines break when they read layers people draw on by hand (extra lines, copies, reversed paths).*
- **Drawing layers:** everything the drafter designs. Routines never read them. *Why: the drafter keeps full freedom over the page.*
- Store well facts (UWI, type, page 1 order) on the objects when the Calcer or import makes them, instead of working them out from geometry.
- A "check drawing" command, run before WNH or Area Tables, lists objects on the wrong layer.

**Agreed (2026-12-04): one big tool, made of pieces.**
- The big tool runs the whole job setup. Each piece (job info, background data, WNH, Area Tables…) is also its own command.
- Pieces share information through the **drawing properties**. The big tool fills them in, and each piece reads them. A value that's missing or still on its placeholder is looked up or asked for by that piece.

- **Operator:** pulled once from the SharePoint **Project Registry** (Firm) and stored in the drawing properties.
- **Registry LSD-SEC-TWP-RGE-MER** = the area of interest (where to query and build), not the well location.

Open: can the Calcer's output be changed?

### From testing `WNHAUTO` (recommendations, not decided)

`WNHAUTO` ([LISP/WNH Auto.lsp](../LISP/WNH%20Auto.lsp)) finds the wells with no picking and lists where it gets stuck. Each job we run adds to this list.

**26104 (Tourmaline, 1 DD well, 2026-12-08).** Page 1: `TOURMALINE DD DEANNE 7-23-38-11`. WNHAUTO gave `TOURMALINE HZ DEANNE 7-23-38-11` and got stuck twice.

| What went wrong | What the drawing shows (checked) | Recommendation |
|---|---|---|
| HZ instead of DD | WNHAUTO takes the type from the `HZ or DD` drawing property, one value for the whole drawing, and it said HZ. Nothing on the path says DD. | **Type on the path's layer:** `Drill Path - HZ` / `Drill Path - DD`. Each well gets its own type, so mixed pads work. The path's shape (heel, long lateral) is used only to warn when it doesn't match the layer. |
| 2 well centres with no path | Two `Wellhead` blocks, state "Placed WC with FILL Hatch", 35.0 m south of the real well and 7.32 m apart. The only clue is a text note, "2 Future W/H's". They look exactly like a real well centre. | **Future wells on their own layer** (e.g. `Topo-WC-Future`) or a "Future" state in the `Wellhead` block. WNHAUTO skips them. |
| (not a stop) Symbol at the bottom hole | The path's far end (= the bottom hole in the coordinate table) has a `Wellhead` block on `Topo-WC-Symbols`, state (Visibility1) **"Found WH"**, rotation 90°. Talha (2026-12-08): drafters use the Found WH state **just for its look** to mark the bottom hole; that's how it has been done. **So "Found WH" doesn't mean "existing wellhead"**, and no routine can read the state as meaning one thing. | See the bottom hole layer below. |

**26104 with the trial layers (DECISIONS A23, 2026-12-08): PASS.** Path on `Drill Path - DD`, the Found WH symbol on `Drill Path - Bottom Hole` (renamed `Topo-BH-Symbols` the same day), the 2 future well centres on `Topo-WC-Future`. WNHAUTO: `TOURMALINE DD DEANNE 7-23-38-11`, same as page 1, nothing stuck; 2 future well centres skipped. Not checked yet: does `WCT` still work after the move?

**26045 (Tourmaline, 3 HZ wells, 2026-12-08).** Page 1: `TOURMALINE HZ KAKWA 1-9-61-4`, `8-9-61-4`, `5-10-61-4`.
- Each path was 2 LINEs joined at the heel; Talha joined them (PEDIT) and put them on `Drill Path - HZ`. WNHAUTO found all 3 well centres correctly.
- **6 future well centres**, two rows of 3 (~4.9 m apart) beside the 3 real ones, same filled symbol as the real wells. Moved to `Topo-WC-Future`: skipped.
- **No bottom hole symbols at all**: the drafter didn't place any, on any layer. WNHAUTO stops on all 3 wells.
- **Decided (Talha): the bottom hole symbol is ideal but optional.** With a path, the bottom hole = the path's end (a note asks for a symbol; one *near* the end but not on it stops WNHAUTO). Vertical well = no path, and a well centre symbol and/or a bottom hole symbol on that spot. Why: on 26104 the symbol sat exactly on the path end, so it was placed from the path and checks nothing (same reason as `WCT`).
- Claude's limit: a lone well centre symbol counts as vertical only in the filled "Placed WC with FILL Hatch" look, so existing wellheads ("Found WH") aren't read as new wells. Check on 23022. Watch: a forgotten path now reads as vertical (26099 had HZ wells with no path); the note says so.

**26045 after the change: PASS.** All 3 names same as page 1, nothing stuck; 3 notes "no bottom hole symbol", 6 future wells skipped. The order also matched page 1, but only because the paths happened to be drawn in that order: still no order rule.

**26012 (Tourmaline, 1 vertical well, 2026-12-08).** Page 1: `TOURMALINE SMOKY 9-14-56-2`. No paths. 4 filled well centre symbols in a row ~4.9 m apart; WNHAUTO made 4 vertical wells (100, 102, 103, 104 in 9-14). The signed plan's coordinate table shows which of the 4 is the real well centre; the plan has a **"Future Wells"** note by the others. The `Found WH` symbol ~3.4 km away was correctly not read as a well. Third job in a row with future wells drawn like real ones. After moving the 3 to `Topo-WC-Future` (by coordinates; too small to click at plan scale): **PASS**, `TOURMALINE SMOKY 9-14-56-2`, same as page 1. The vertical rule works.

**Job with `TOURMALINE KAKWA 5-12-64-10` (1 vertical well, job number to fill in, 2026-12-08).** 5 future wells ("Future Wells" notes, 4.88 m apart). 4 moved to `Topo-WC-Future`; one **sits under the real well's big symbol**, so it can't be seen or clicked and came out as a second vertical well (`102 KAKWA 5-12-64-10`). WNHAUTO printed both points (4.88 m apart); page 1's well centre coordinates say which is real. Added `WCFUTURE`: type the point WNHAUTO printed and it moves that symbol to `Topo-WC-Future`.

**25475 (Tourmaline, 1 DD well, 2026-12-08): PASS.** `TOURMALINE DD KAKWA 3-6-61-7`, same as page 1. Only change: the path moved to `Drill Path - DD`. The bottom hole symbol is drawn but left on its old layer, so a note asks for `Topo-BH-Symbols`. 2 future wells were already on `Topo-WC-Future`.

**25420 (Tourmaline, 2026-12-08): two surface locations on one page 1.** 4 new HZ wells from LS 5-6-57-1, then "&" 2 existing wells (1 vertical, 1 HZ 102) from LS 8-1-57-2, another pad. Each block has its own DRILLED line and LS line.
- Today the LS line is fields on the `Sur LS/Sec/Twp/Rge`, `Mer` properties (WNH writes the first well's surface), so only **one** surface block works. The DRILLED wording (HORIZONTALLY / DIRECTIONALLY) is typed in the template; WNH only fixes WELL/WELLS.
- Idea (Claude): group wells by surface LS (new first, then existing groups, joined by "&"); each block = names + DRILLED line + LS line; first block keeps the fields, extra blocks plain text.
- **First WNHAUTO run, as drawn:** paths still on `Drill Path` (each well = a 2-point polyline well centre -> heel + a LINE heel -> bottom hole), so all 8 filled symbols (4 well centres + 4 bottom holes) came out as vertical wells. Page 1 header not found (known issue). Existing: only the HZ one (AER line) found, without its 102; the vertical existing well has no AER line, but the database points (`ERCB Wells - SurfaceHole_AB` / `BottomHole_AB`, 6 each) have it. The 102 is only in a text on `Topo-Text`.
- **Surface LS doesn't match (checked from the old inventory):** WNH puts the 4 new well centres in LS 8-1-57-2; page 1 says LS 5-6-57-1. The range line runs between the new pad and the existing wellheads (~50 m west). WNHAUTO now shows each surface LS next to page 1's LS line, to test this on every job.
- **Why the surface LS is wrong (PROBELS, 2026-12-08):** the new well centres sit within ~10 m of the Rge 2 / Rge 1 line. WNH takes the nearest full section label as the section centre: Sec 1 57-2-6 (801 m away) beats Sec 6 57-1-6 (955 m). But the full labels aren't at the section centres: Sec 6's full label is 146 m east of its number-only label "6", and each section has both kinds. Halfway between the number-only labels of Sec 1 and Sec 6 lies just west of the pad, so the pad is 7-18 m inside Sec 6, as page 1 says. One LSD line on `LSD-Lines & Labels` starts at the pad's easting and runs east into Sec 6, likely its west edge. WNH reported 43 m to the nearest LSD line, so it gave no warning. **The label-based 4 x 4 split can't be trusted this close to a boundary.**
- Recommendation (not decided): take the LSD from the official ATS grid, as polygons. `postgis20` has `igi.ats_lsd` (and `ats_section`); `JOBINFO` can already bring any data set in. Each well centre / bottom hole then gets the LSD polygon it is inside (exact), and a warning when it is within a few metres of the polygon's edge.
- **`ats_lsd` checked (2026-12-08):** brought into a copy of 25420 with `JOBINFO` (TWP unticked): 36 LSD polygons on layer `ats_lsd`, object data table `ats_lsd` with `lsd`, `sec`, `twp`, `rge`, `mer`, `qtr`, `descriptor` (e.g. `LSD-05 Sec-06 Twp-057 Rge-01 Mer-6`). Nearest to the pad: LSD 5-6-57-1 W6 and LSD 8-1-57-2 W6. Only the area around the PLSR lands (+200 m) comes in, so far bottom holes may be outside it.
- **Built:** WNHAUTO takes each point's LS-SEC-TWP-RGE-MER from the `ats_lsd` polygon it is inside; outside every polygon it falls back to the section labels and lists those points. Near-edge warning measured to the polygon edge.
- **WNHAUTO with `ats_lsd` (2026-12-08):** the 4 new names still right. Well centre 4 (the easternmost) is **inside LS 5-6-57-1, 1 m from its west edge**. Well centres 1-3 (3.7-11 m further west) are **outside every LSD polygon**: they sit in the gap between Sec 1 Rge 2 and Sec 6 Rge 1, i.e. the **range line road allowance** of the ATS grid. The fallback (section labels) then said LS 8-1-57-2. Page 1 calls all 4 LS 5-6-57-1. The existing wellhead is inside LS 8-1-57-2, 23 m from its edge. The 5 bottom holes (1.5-3 km away) are outside the 36 polygons that came in (PLSR lands + 200 m).
- **Open:** (1) what rule drafters use for the LS of a well centre in a road allowance; (2) how much `ats_lsd` `JOBINFO` should bring in so the bottom holes are covered (e.g. the whole townships in the list).
- Page 1 order here: 9-5, 8-5, 1-5, 13-1 = well centres north-east to south-west along the row (one data point).
- **On hold (Talha):** the DRILLED wording rules (HZ / DD / vertical / mixed), THEORETIC and the "&" joiner. Talha will go through different plans first. Freehold: not now.
- **WNHAUTO run, 2026-12-09 (paths on the trial layers):** the 4 new names right, in the reverse order of page 1. No `ats_lsd` in that copy, so the new wells' LS came from the section labels: LS 8-1-57-2 instead of 5-6-57-1. Existing: only the HZ one (AER line), as `TOURMALINE HZ SMOKY 5-1-57-2` without its 102; the vertical `TOURMALINE SMOKY 8-1-57-2` missed (no AER line). The existing wells' type came from the drawing's `HZ or DD` property. Talha confirmed: 8-1-57-2 is vertical, 5-1-57-2 is HZ.
- **Decided (Talha, DECISIONS A24): existing wellheads on their own layer, `Topo-WH-Existing`,** read like new wells: path from the wellhead on `Drill Path - HZ` / `- DD` = that type; a bottom hole symbol on the wellhead = vertical. Built the same day; to test on 25420.
- **Database (Talha's query, 2026-12-09):** `ihs.bottom_hole` has `well_name`, `well_uwi`, `well_licence_number`; `surface_hole` and `well_bore` have only the licence number (the link). 5-1: `TOURMALINE 102 HZ SMOKY 5-1-57-2`, UWI `02/05-01-057-02W6/0`, licence 0472309 = page 1. 8-1: the only W6 well ending in 8-1-57-2 is `TOURMALINE HZ SMOKY 8-1-57-2` (licence 0460913, suspended), also on abadata; its bottom hole is by the pad and it has no drill path, so it was marked HZ wrongly. Page 1 writes it without HZ.
- **Decided (Talha, DECISIONS A25): option B.** Existing wells take the AER name; HZ / DD dropped (with a note) when there's no `well_bore` line. Built; to test on 25420 after `JOBINFO` brings in `surface_hole`, `bottom_hole`, `well_bore` and `ats_lsd`.
- **Page 1 with two pads (Tourmaline KAKWA, MSL 111515, Talha's example 2026-12-09; job number to fill in):** block 1 = 3 new (102 HZ KAKWA 13-1-63-9, 103 HZ KAKWA 13-1-63-9, HZ KAKWA 5-1-63-9) then 2 existing in black (HZ KAKWA 15-31-62-8, HZ KAKWA 1-6-63-8), DRILLED line, LS 11 Sec 31 Twp 62 Rge 8 W6M; "&"; block 2 = 4 new, DRILLED line, LS 6 Sec 31 Twp 62 Rge 8 W6M. **So: one block per surface location (where the wells are drilled from), new or existing; inside a block new first (blue), then existing (black).** Two new wells end in 13-1-63-9: 102 is listed first. `P1NAMES` report now groups by surface location only.
- **`P1NAMES` (DLL, database instead of drawing data), 2026-12-09: PASS.** All 6 names and both LS lines = page 1. Well centres 2-4 in the road allowance got LS 5-6-57-1 (east, A26); well centre 1 inside it, 1 m from the edge. Existing wellheads matched AER surface holes 0.88 m and 0.93 m away (licences 0460913, 0472309); 8-1 written without HZ (A25). Page 1 found (layout "1"), which WNH never did on this job.

**Bottom hole layer (Talha's question, 2026-12-08).** Today a new well's bottom hole is only the far end of the drill path. Its symbol shares `Topo-WC-Symbols` with the well centres, and any state is used (26104: "Found WH"). Existing wells already have their own bottom hole layer (`ERCB Wells - BottomHole_AB`, from the AER data).

Recommendation: **yes, one layer for our new bottom holes** (name to agree, e.g. `Topo-BH-Symbols`), one point or symbol per well. Drafters can keep the same `Wellhead` block and whatever state they like the look of; **the layer says what it is**, not the block state.

**Suggested layers so far (names not agreed):**

| Layer | For | Replaces |
|---|---|---|
| `Drill Path - HZ` | Our new horizontal drill paths | `Drill Path` + the `HZ or DD` property |
| `Drill Path - DD` | Our new directional drill paths | same |
| `Topo-BH-Symbols` | One bottom hole symbol per new well (any `Wellhead` state) | the bottom hole symbol on `Topo-WC-Symbols` |
| `Topo-WC-Future` | Future well centres (not on this plan) | the same filled symbol on `Topo-WC-Symbols` + a text note |

**Not a cross-check: the well coordinate table** (Talha, 2026-12-08). The table on page 1 (well centre and bottom hole Northing / Easting) is made by the `WCT` command **from the same drawing**, so it can't confirm the paths. It is a **dependency** instead: if paths or symbols move to new layers, `WCT` must still find them.

Before adding any of them: check which routines and templates use `Drill Path` and `Topo-WC-Symbols` (DLO and Section Selection use `Topo-WC-Symbols`), then agree the names with the CAD manager.
- *Why:* the bottom hole decides the name (LS-SEC-TWP-RGE and the UWI), so it should be stated, not worked out. It also covers the cases a path end can't: a vertical well (bottom hole on the well centre), a path drawn backwards, or a path that splits.
- *Cross-check:* WNHAUTO checks that the path's far end is on a bottom hole point and stops when they don't agree, instead of guessing.
- *Cost:* drafters place one more object per well (or the Calcer / a routine places it).
