# Civil 3D Page 1 Automation (IGI)

Tools and notes for automating page 1 of IGI wellsite plans in Civil 3D 2026: the well name header, area tables and job setup.

**Start here.** This file says where everything is and where we left off. Keep it up to date at the end of every working day.

## Where we left off (2026-12-22)

| Piece | Status | Next |
|---|---|---|
| **WNH** (Well Name Header, LISP) | Live on `O:` (picking version + Esc layer fix, 2026-12-04) | Drafter feedback; open questions in [DECISIONS.md](DECISIONS.md) §A |
| **WNH Auto** (`WNHAUTO`, LISP, 2026-12-08) | **Replaced by `P1NAMES` in the Job Setup DLL (2026-12-09).** [LISP/WNH Auto.lsp](LISP/WNH%20Auto.lsp) finds every well with no picking and lists where it's **STUCK**, next to what page 1 says. Trial layers (DECISIONS A23, A24): `Drill Path - HZ/DD` (layer = type), `Topo-BH-Symbols` (optional; path end = bottom hole), `Topo-WC-Future`, `Topo-WH-Existing` (existing wellheads, named from the AER data: A25, 2026-12-09). Helpers: `WNHLAYERS`, `WCFUTURE`. Surface LS in the report. LS from the official `ats_lsd` polygons (brought in by `JOBINFO`), else section labels. **Pass:** 26104, 26045, 26012, 25475. Load Well Name Header.lsp first. | Kept for reference. Results per job in [Investigation/README.md](Investigation/README.md#from-testing-wnhauto-recommendations-not-decided) |
| **Area Tables** (LISP `AREAINFO`) | **2026-12-15: Area Required only, tested on 26095: Pad, 20.00 and Variable areas = signed.** Road width = B20: `Prop-AR` = road outline, **only checked, never a row**; width pieces on non-plotting `Prop-AR 20` / `Prop-AR Variable` (one row each); a road with no pieces = WARNING, not in the table. Cut corners go with their piece (B21, Chase). Length = centreline cut at piece edges; report lists every centreline piece. Table placed next to the signed one (company table functions). | **2026-12-16:** the 2 extra centreline lines on 26095 were a display copy on top of the centreline and a measuring line (found with `CLLINES`, deleted on the test copy). `AREAINFO` now warns about centreline pieces on top of each other and a centreline longer than area ÷ width (not tested yet). To do: test (expect 827 / 165; signed 826), drafting rule "only the centreline on that layer", ask Chase about the display line. **2026-12-17/18: auto split.** `AUTOCL` (auto-centreline test, [AutoCentreline.lsp](LISP/Area%20Tables/AutoCentreline.lsp)) and `EDGES` ([Investigation/inv-edges.lsp](Investigation/inv-edges.lsp)): reads the `Prop-AR` outline, labels every edge (side / cut corner / end / variable), splits it into width pieces on non-plotting `AI Test Pieces` and adds them up like the table. On rebuilt copies it matches 26095, a 10 m job and Pad Site Example (15 / 20 / Variable); rules in [Worklog/2026-12-18.md](Worklog/2026-12-18.md). **2026-12-21: 10 real jobs.** Passed in Civil 3D: 22073, 26050, 26052, 26158; 26137 and 26105 fixed (rerun pending); 26070 = drafter difference, accepted. New rules: step, shared width at a bend, snap to the other side's width-change corner, road end Variable only for a "funnel" (under 25° and longer than the width). **Chase: standardize** (B22); standards B23–B25 (split straight across; funnel end = Variable; short slant = Variable). See [Worklog/2026-12-21.md](Worklog/2026-12-21.md). **2026-12-22: generated centreline + cut corners.** `EDGES` now draws its own centreline (B26: through the middle of every cross line), cut per piece in the piece colour with its length, and gives the length column from it. A cut corner where the width changes goes with the narrower road (B26, Talha). Cut corners found by shape (both legs whole 5 m, 10 m or more, uneven ones too: 25420 = 15 × 20). Bench of 30 jobs: 26050, 26051, 26070, 26095, 26137, 26158, 26248, 25030, 25420 match. Can't do yet: curves (26045), very short roads (25220, 26184), T-junction (25305), widths drawn off (25154); small 5 × 5 slants stay Variable (question for Chase). See [Worklog/2026-12-22.md](Worklog/2026-12-22.md). To do: Chase's answer on small slants; curves, short roads, T-junctions; length gaps (26369, 25420, 26234). Then: site type (Pad / Riser / Well), CSF check, Road Allowance row, `Prop-RW` width, acres total (converted vs summed, B9) |
| **Job Setup** (C# DLL, `JOBINFO`), own repo [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup) | **Deployed 2026-12-14 (2026 + 2027, with `P1NAMES` and `WNHLAYERS`).** Fills the drawing properties from the registry CSV on `O:` (C11). County and townships from the latest PLSR, drawn with TWP (C13–C17). **Background data done (2026-12-08, `bin\Test9`):** the window lists every data set in `postgis20` (backups hidden); each comes in on its import profile's layer with its object data; DIDS then runs `DIDSLAYERS`. Tested: wells (bottom hole, surface hole, well bore, 13 each) and DIDS (44). | See **Pick up here** below |
| **Full automation** (investigation) | Drafters' background data steps written down (query, SDF, profile, `DIDSLAYERS`); company layer list saved in [Standards/](Standards/README.md) | Watch one DIDS import: the "create object data" step |

### Pick up here

**Drafting standard for P1NAMES (layers, what goes where, why):** [Standards/P1NAMES-Drafting-Standard.md](Standards/P1NAMES-Drafting-Standard.md). Work logs: [2026-12-10](Worklog/2026-12-10.md), [2026-12-11](Worklog/2026-12-11.md). **PDF for drafters (2 pages):** [Standards/P1NAMES-Quick-Guide.pdf](Standards/P1NAMES-Quick-Guide.pdf) (made by the .py next to it).

**Test plan (20 jobs must PASS before the area tables):** [Testing/P1NAMES-test-plan.md](Testing/P1NAMES-test-plan.md).

Full log of 2026-12-09: [Worklog/2026-12-09.md](Worklog/2026-12-09.md).

**2026-12-14: `P1NAMES` is deployed to every drafter (Civil 3D 2026 and 2027), loaded from `O:` by `acaddoc.lsp`.** How and how to update: the Job Setup README, "Deployed". Drafters get the [2-page PDF guide](Standards/P1NAMES-Quick-Guide.pdf). Work log: [2026-12-14](Worklog/2026-12-14.md).

**Now (2026-12-22): `EDGES` draws its own centreline per piece and finds cut corners by shape (B26); 30-job bench and open cases in [Worklog/2026-12-22.md](Worklog/2026-12-22.md). Before (2026-12-21): `EDGES` tested on real jobs; road-splitting standards decided (DECISIONS B22–B25); see [Worklog/2026-12-21.md](Worklog/2026-12-21.md). Before: `EDGES` splits the `Prop-AR` outline into width pieces by itself (test); see [Worklog/2026-12-18.md](Worklog/2026-12-18.md) and [2026-12-17](Worklog/2026-12-17.md). `AREAINFO` does the Area Required table only, one table at a time; length checks added; see [Worklog/2026-12-16.md](Worklog/2026-12-16.md) (and [2026-12-15](Worklog/2026-12-15.md)).** Earlier plan: one base list of rows, measured and rounded once, every table built from it; acres per row from the rounded ha, totals = sums; Disposition is the main table; exact overlaps. Survey of 44 real 2026 plans (rules, formulas, layers, questions): [LISP/Area Tables/Plan survey 2026.md](LISP/Area%20Tables/Plan%20survey%202026.md); how the live ARTS calculates: [How ARTS calculates.md](LISP/Area%20Tables/How%20ARTS%20calculates.md). **`AREAINFO` (2026-12-14) is LISP, not the DLL** (Talha: the production DLL is not touched; start with LISP): [LISP/Area Tables/AreaInfo.lsp](LISP/Area%20Tables/AreaInfo.lsp), APPLOAD it. Read only (the regions it makes to measure overlaps are deleted again), lists the layers and the 5 tables from today's layers; Talha runs it on simple jobs first (26046, 26134, 26054) and compares with the PDF, then we add layers only where a job shows we need one. Step 1 = calculate and show (compare with 26345, 26133, 23022, 23033), step 2 = write. Rick (drafter) tests `P1NAMES`. **Was:** the area tables (same DLL). Fitting the header in its box is the second priority.**

**`P1NAMES` so far** (Job Setup DLL, command `P1NAMES`; rules in DECISIONS A23-A32):
- **Finds every well with no picking** (stage 1): drill paths (one polyline each on `Drill Path - HZ/DD`), well centres (`Topo-WC-Symbols` on the path end), vertical wells (WC + `Topo-BH-Symbols`), skips `Topo-WC-Future`, existing wellheads on `Topo-WH-Existing`. LSD from `ats_lsd` (road allowance: the LSD to the north / east, A26), strike area from `strike_region` (most recent, abbreviation: A28, A29), existing wells' names from the AER tables (A25), 100 / 102 from the AER UWIs. Anything it can't decide is listed as **STUCK**. **25420: PASS** (all 6 names and both LS lines = page 1).
- **Writes the whole page 1 header** (stage 2, A30, A31): title, names in blocks by surface location, WELL(S) … DRILLED line, LS line, "&", county. One window: names in order (Move Up / Down; 102 / 103 follow), Page 1 layout, title presets, **title from dispositions** (Pad site MSL / Access road LOC, each with an amendment tick, worded as the plans have it), county (County property, else the job's PLSR, else typed), DRILLED lines, preview, report. Write = one U to undo; updates the drawing properties (Sur …, BH …, Mer, Strike Area, HZ or DD, County if empty).
- **Where it writes:** the layout picked in the window's Page 1 list (every layout with a "PLAN SHOWING" title and name lines under it). It works down from page 1's title, on the title's centre line, using the gaps it measures on that page; each new line copies the old line's look (style, height, layer, colour; existing wells ByLayer).
- **Template option** (A32): page 1 with lines deleted borrows them from `O:\IGI\Cad Support\Template\Well Site.dwt`; no page 1 at all: pick one of the template's page 1 layouts and it's copied in. The template is opened **read-only and never saved**.
- **Check report:** the header lines as read (height on the sheet, kind), the lines written, and a warning for old header lines left on page 1.
- **Test31 (2026-12-11):** each DRILLED line is a drop-down (WELL / WELLS / EXISTING × HORIZONTALLY / DIRECTIONALLY / VERTICALLY, then page 1's own "FROM ..." part), and can still be typed in. **+ Add a DRILLED line** adds more under the same surface location (e.g. one per well type), ✕ removes one. Two or more DRILLED lines are spaced like the DRILLED-to-LS gap (Claude's pick: page 1 never had two to measure).
- **Test30 (2026-12-11, A43):** **new window**: a red box at the top lists what to fix in the drawing (plain words, **Zoom to it**, **Re-check drawing**), but page 1 can still be written without fixing them (the drafter's call); well cards (type tag, surface → bottom hole, drag `≡` or ▲ ▼ to order, names can be typed over, marked "typed in"); title quick buttons + MSL / LOC; one DRILLED box per surface location with its well types; county with where it came from; preview; Good to know. The "= page 1 / not found by P1NAMES" comparisons are gone. **Write on to Page 1**, then the header follows the cursor on page 1: click to place it. Stacked duplicate symbols are reported as "Hidden duplicate at X … delete the one on `Topo-WC-Symbols`". Mockup: https://claude.ai/artifact/GdG6WEBgF9tRSbeoVj3mV7 (private). **Open question:** the DRILLED wording when HZ and DD wells share a surface location.
- **Test29:** an ATS line is used only if it separates two LSDs (the calc'd lines stop at quarter lines; LS 3 / LS 4 is inside a quarter, so the PECO 1-23 gets a CHECK note). **Later (research):** work out the LSD lines from the calc'd section / quarter lines. Open issue and questions: [Investigation/LSD-near-a-line.md](Investigation/LSD-near-a-line.md).
- **Test28:** the ATS Lines check now starts 10 m from an LSD line (was 3 m): 26163-style PECO job, 1-23 well centre just over 3 m into LS 3 by `ats_lsd`, LS 4 on the signed plan. 26163 (BRAZR / PEMBINA overlap, not signed yet): PASS by A28.
- **Test27 (2026-12-10, A42):** a point within 3 m of an LSD line in `ats_lsd` is decided by the calc'd `ATS Lines` in the drawing (the KAKWA 15-12 bottom hole: 1.55 m into LS 15 by the ATS Lines, 0.22 m inside LS 14 in `ats_lsd` / `Fabric-Quarter`). No ATS line near: a CHECK note. **PASS: 15-12 came out right.**
- **Future research (Talha):** how the calc'd ATS lines and LSDs are calculated, and the rules behind them (e.g. 20.12 m road allowances), so plans are clean from the start.
- **Test26 (2026-12-10, A41):** an already licensed well takes its LSD from the licence (KAKWA 4-23 pad: the 15-12 bottom hole on the LS 14 / 15 line came out 14-12). RESTHA / SMOKY pad: with the missing wellheads drawn, all 6 existing wells found (3-21 isn't on the signed plan: to check).
- **Test25 (2026-12-10): `WNHLAYERS` is in the DLL.** Creates the well layers `P1NAMES` reads (`Drill Path - HZ`, `Drill Path - DD` like `Drill Path`; `Topo-BH-Symbols`, `Topo-WC-Future`, `Topo-WH-Existing` like `Topo-WC-Symbols`); existing layers are left alone. No need to load the LISP.
- **Test24 (2026-12-10, A40):** a lone bottom hole symbol outside the `Prop-WS` footprint is ignored with a note (only wells starting on the pad count). Waiting: the AER query for the RESTHA / SMOKY pad (page 1 lists existing 4-25, 102/4-25, 1-36 with no wellhead drawn; the drawing has an existing 3-21 not on page 1).
- **Test23 (2026-12-10, A39):** a drawn existing wellhead keeps its own licence (a new well can't take it), and existing wells' numbers count as taken in their LSD. RESTHA / SMOKY pad: open questions on lone bottom hole symbols far from the pad and the AER wells on the pad.
- **A38 (2026-12-10):** directional wells always have DD in the name; `P1NAMES` already does this (no new build).
- **Test22:** existing wellheads count only inside the pad footprint (`Prop-WS` closed polyline, A37); found wellheads elsewhere are ignored with a note. **PASS on the Cenovus BERLRW job** (4 names, LS, county = page 1).
- **Test21:** a single straight LINE on `Drill Path - HZ/DD` is a whole path (drafting standard: one polyline OR one line per path).
- **Test20:** KAKWA came out right (all names, numbers, both blocks) except the county line, which was borrowed from the template (MTEXT) and kept the template's left / right position; now centred.
- **Test19 (KAKWA two-pad job, A33-A36):** wells already licensed keep their AER number (102 / 103 HZ 13-1-63-9, HZ 5-1-63-9); existing wellheads matched one to one within 15 m; existing wells named like new ones (TOURMALINE HZ KAKWA 15-31-62-8, not the AER's ECA ROUTE ...); the report lists wells licensed on the pad but not drawn (NETOOK 9-2-63-9). Before: the LS 6-31 block already matched page 1; the 13-1 / 5-1 numbers and the existing wells didn't. KAKWA needed its drill paths moved to `Drill Path - HZ` first.
- **Fixed in Test18:** on the template's page 1 (single block, no "&") the lines after the "&" were written at "no value" (invisible). The space around "&" now = the DRILLED-to-LS space; Write stops rather than write at an unmeasured gap.

**Test (Talha):** new Civil 3D session, NETLOAD `bin\Test31\IGI.JobSetup.dll`, `P1NAMES` on copies of 25420: (1) page 1 untouched, (2) page 1 lines deleted, (3) page 1 deleted (bring in the template's). Then 26104, 26045, 26012, 25475, the KAKWA two-pad job. Send the Report tab and the "lines written" list when something looks wrong.

**Second priority: fitting the header.** A two-block header (25420) runs into the ELEVATIONS / LEGEND boxes; the template's top box fits one block. To decide (Talha): what drafters do then (smaller text / closer lines, a taller top box, or fewer lines). Then `P1NAMES` measures the box and warns before writing.

**Next: area tables** in the same DLL (discovery: [LISP/Area Tables - Discovery.md](LISP/Area%20Tables%20-%20Discovery.md)). Later: one command for all of page 1 (header + area tables + …), reading the drawing once.

Still open from WNHAUTO (LISP trial, kept for reference):
- **`ats_lsd` coverage:** `JOBINFO` brings in only the PLSR lands + 200 m; `P1NAMES` reads `ats_lsd` straight from the database, so this only matters for the LISP.
- Drafters' old AER imports have no well name; `P1NAMES` gets names from `postgis20` instead.
- On hold: the DRILLED line wording for several surface blocks (Talha will look at plans); Freehold.

Job Setup:

1. **Fractional unsurveyed township.** TWP fails on it; `JOBINFO` skips it with a message for now. Solve it **in our DLL**, don't touch TWP. Details in the Job Setup README ("TWP bug", "Still to do"). Talha to show the job where it went wrong.
2. **New layers' look** (waiting on the CAD manager, not blocking). Missing layers are created with AutoCAD defaults. Ask: *"Which one is the master for layers: `Cad Standards folder\Well Site.dws`, `Well Site.dwt`, or the layer list you sent me?"* Then copy only missing layers from it; never change existing ones.
3. Later: build to `bin\Release`; `settings.json` (database login) onto drafters' PCs; release the sync job v2.1.0.

Out of scope: pipelines.

## What's where

| Path | What it is |
|---|---|
| [DECISIONS.md](DECISIONS.md) | Every decision: what, why, who. Open questions per section. |
| [LISP/](LISP/) | WNH routine and docs, Area Tables work, strike areas file |
| [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup) | Job Setup DLL (`JOBINFO`), own repo, local clone `Documents/Projects/Civil3D-JobSetup`. Full setup in its README. |
| [Investigation/](Investigation/README.md) | Full page 1 automation: findings and the agreed design |
| [Civil3D-2026-LISP-Config-README.md](Civil3D-2026-LISP-Config-README.md) | What loads when Civil 3D 2026 starts (`O:\IGI\Cad Support\AutoCAD 2026`) |
| [Civil3D-2027-LISP-Config-README.md](Civil3D-2027-LISP-Config-README.md) | Same for 2027 |
| [Standards/](Standards/README.md) | **Company layer list** (142 layers, from the CAD manager, 2026-12-07). The reference for any tool that uses layers. |
| [Well-Naming-Rules.md](Well-Naming-Rules.md) | Official well naming rules |
| [Learning/](Learning/README.md) | Concepts in plain words (CSF, well types…) |
| [tools/](tools/) | Helper scripts (strike tracts, page 1 doc) |
| `Practice Job/` | Real job drawings for testing. **Local only, never pushed.** |

## Rules

- **The repo is public.** Push LISP and code. Never push drawings, client files, screenshots or secrets (`settings.json`).
- **Don't touch `O:` or existing routines** without asking. Work on a copy, test, then copy to `O:` and archive the old one.
- **Nothing is guessed.** If the drawing or data doesn't say it, the tool asks the drafter.
- Commits say what was done and why. No co-author lines.

## Related

- **[Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup)** (from 2026-12-07): its README has the full setup. When something changes in either repo, update both READMEs.
- **SearchRequestAutomation** (`Documents/Projects/SearchRequestAutomation`): reads the same Postgres database (`postgis20`) and holds the SharePoint app login used for now.
