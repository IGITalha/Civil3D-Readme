# Decisions Log

Every decision made on the page 1 automation work: what was decided, why, and who decided. Newest at the bottom of each section. **Open questions** are at the end of each section.

Who: **User** = drafter (project owner) · **Manager** = confirmed with the user's manager · **Claude** = proposed by Claude and accepted.

---

## A. Well Name Header (WNH)

| # | Date | Decision | Why | Who |
|---|---|---|---|---|
| A1 | 2026-11-25 | One command, `WNH`, fills the page 1 well name lines | The user wants "run a command and it does the thing" | User |
| A2 | 2026-11-25 | Read everything from the drawing, **not UDP** | "Nobody uses UDP right now"; UDP only ever held one bottom hole | User |
| A3 | 2026-11-25 | New wells come from `Drill Path` polylines (pad end = well centre, far end = bottom hole); locations come from `10-Section Labels` with a 4 × 4 LSD split | It's what every job already has; verified on 26345 even with labels deleted and properties wrong | Claude |
| A4 | 2026-11-25 | Find page 1 automatically (`PLAN SHOWING…` title on the sheet + name lines under it) and **replace** the lines in place; move the lines below; fix WELL/WELLS | The template has one placeholder line; jobs have several; nobody should have to select them | User / Claude |
| A5 | 2026-11-25 | Follow OGCR 13.020 (36 characters; licensee; optional particulars; field or strike area; bottom hole LS-SEC-TWP-RGE). Use the AER Map-94 list for abbreviations. | Official rule. Reference in `Well-Naming-Rules.md` | User (asked for the rules) |
| A6 | 2026-11-26 | **One `.lsp` file** for the tester (Map-94 list built in) | The tester should load one file and nothing else | User |
| A7 | 2026-11-26 | Existing wells on the pad come from AER survey lines (`ERCB Wells - Directional_Lines`, `well_bore`) starting within 100 m of a new well centre. Copies are skipped; a drawn path + survey of the same well count once. | 23022 shows them; they weren't being picked up | Claude |
| A8 | 2026-11-26 | Existing wells are **listed only for Tourmaline** (black, ByLayer); new wells keep the template colour (blue) | IGI naming sheet; **confirmed with the manager** | User / Manager |
| A9 | 2026-11-26 | Existing wells **always count** for 100/102 numbering, even when not listed | Otherwise a Whitecap well in the same LSD as an existing one lost its 102 (bug found in testing) | Claude |
| A10 | 2026-11-26 | UWI: wells ending in the same LSD get 100, 102, 103…, existing first; a `Bottom Hole 102/…` label overrides | AER UWI rules (location exception = licence order in the LSD) | Claude |
| A11 | 2026-11-26 | **Ignore the UWI drawing property** for drill-path wells | One value for the whole drawing put 102 on every well in the live test on 23022 | User approved the fix |
| A12 | 2026-11-26 | Strike area is **looked up per bottom-hole section** from the AER Order System (BOS) tract tables (field orders win over strike areas) | The user asked "is there not a way to look it up"; the drawing has no strike boundaries | User |
| A13 | 2026-11-26 | The strike lookup lives in a **separate, readable** `Well Name Header - Strike Areas.txt`, not inside the `.lsp` | The user didn't want a big encoded table in the routine | User |
| A14 | 2026-11-26 | Don't use the company Postgres `strike_region` table | No routine uses it; it would need DB credentials in LISP; the AER data gives the same answers | Claude, user agreed |
| A15 | 2026-11-26 | Client styles in one table, `WNH_CLIENTS`: CVE shows 100; Tourmaline lists existing wells; Whitecap short form WCP; Acerta short form AOC. Unknown clients get defaults plus a note. | Checked against the AER ST37 well list; **CVE always 100 confirmed with the manager** | User / Manager |
| A16 | 2026-11-26 | The short form is used **only when a name would be over 36**, per line, and flagged in the window | User decision. ST37 shows companies don't switch forms just for length, but the 36-character rule applies. | User |
| A17 | 2026-11-26 | Header fitting (shrink text to fit the space) is built but **switched off** (`WNH_FIT nil`); names keep page 1's size | "Let's not decide the height and width for now" | User |
| A18 | 2026-11-26 | Only lines ending in a location (or `X-XX-XX-XX`) count as name lines; when there are several page 1 layouts, ask which | The template's Participant Involvement Map also says "PLAN SHOWING"; the template has 6 page 1 layouts | Claude |
| A19 | 2026-11-26 | The order is chosen in a **window** (Move Up / Move Down, Notes, Write / Cancel); the Yes/No/**Strike areas** prompt is removed | The user wants to set the order in the pop-up and trusts the strike lookup | User |
| A20 | 2026-11-26 | Work on branch `feature/well-name-header`; don't write to `O:` without asking | `O:` is shared by everyone | User / Claude |
| A21 | 2026-12-03 | **Drafters pick the wells in page 1 order.** WNH shows only the drill path, label, well symbol and section label layers, then restores all layers afterwards (also on Esc). The drafter picks each new well centre (W/C), then the existing wellheads (W/H) to list. The pick order is the page 1 order, so Move Up / Move Down is no longer needed. WNH follows the drill path from each picked well centre (joining pieces). For other clients, existing wells aren't picked: WNH still finds them automatically for 102/103 numbering. **This is a stopgap: the goal is full automation later** (to be planned with the user). | Removes the guess about which symbol is a new well, stops wells without a path from being dropped, and fixes path pieces (Scenarios rows 1, 3, 5, 6). | User |
| A22 | 2026-12-03 | **Well type is never guessed.** A path from the well centre means a deviated well; WNH asks **once per pad** "HZ or DD?", and any well can be changed in the window. **No path:** WNH asks "Vertical, or is the path missing?" | A path can't tell HZ from DD; on 26099, missing paths were HZ wells, not vertical (Scenarios row 4) | User / Claude |
| A23 | 2026-12-08 | **Trial the layer standard in `WNHAUTO`** (automatic WNH, no picking; `LISP/WNH Auto.lsp`). Paths on `Drill Path - HZ` / `Drill Path - DD` (layer = type), one bottom hole symbol per well on `Topo-BH-Symbols` (any block state), future well centres on `Topo-WC-Future`. A vertical well = well centre symbol with a bottom hole symbol on it. `WNHLAYERS` creates the layers. Bottom hole layer renamed from `Drill Path - Bottom Hole` to `Topo-BH-Symbols` the same day (matches `Topo-WC-Symbols`; User). **Names not agreed yet**; WNH (picking) unchanged. | 26104: HZ instead of DD (one property for the whole drawing), future wells looked like real ones, the bottom hole symbol was a "Found WH" state used for its look. Details in `Investigation/README.md`. | User |
| A24 | 2026-12-09 | **Existing wellheads on their own layer, `Topo-WH-Existing`** (trial, in `WNHAUTO`). Each is read like a new well: a path from it on `Drill Path - HZ` / `- DD` gives its type; a bottom hole symbol on it (`Topo-BH-Symbols`) = vertical; neither = stuck. Listed for Tourmaline, counted for 100/102 for everyone. UWI from a `Bottom Hole 102/..` label, else numbered from the drawing with a warning. AER survey lines on the pad with no wellhead on the layer are noted, not counted. Nothing on the layer = the old way (AER lines, type from `HZ or DD`). `WNHLAYERS` creates it. | 25420: the vertical existing well has no AER line, so it was missed; existing wells' type came from one drawing property; they shared `Topo-WC-Symbols` with the new well centres | User |
| A25 | 2026-12-09 | **Existing wells are named from the AER data, not the drawing** (replaces the type part of A24). Wellhead on `Topo-WH-Existing` → the `surface_hole` point within 5 m (trial) → its licence → the `bottom_hole` point with that licence → `well_name` as it is (type, 102 and strike included) and `well_uwi` (for 100/102 numbering). **AER name says HZ / DD but no `well_bore` line for that licence: written without the HZ / DD** (vertical), with a note (option B). Data from `JOBINFO` (object data tables `surface_hole`, `bottom_hole`, `well_bore`); missing = stuck. Paths and bottom hole symbols on existing wellheads are ignored. | 25420: AER (and abadata) call 8-1-57-2 `TOURMALINE HZ SMOKY 8-1-57-2`, but it has no drill path and page 1 writes `TOURMALINE SMOKY 8-1-57-2`. `102 HZ SMOKY 5-1-57-2` matches page 1 exactly. Option B matches the drafter; one job so far. | User |
| A26 | 2026-12-09 | **Road allowance: the LSD to the north / east.** A point in a road allowance (outside every LSD) takes the LSD on its east side (north-south road allowance, e.g. a range line) or north side (east-west road allowance); at a crossing, the north-east one. Shown with a note so the drafter can check. | Talha: "usually to the north and east". Matches 25420: well centres in the Rge 2 / Rge 1 road allowance, page 1 says LS 5-6-57-1 (the east side). **Same as the AER rule for bottom holes** (Unique Well Identifiers, March 2023, "Road Allowances"): a well that ends in a road allowance is referenced south (S) or west (W) of the LSD in its UWI, i.e. the LSD named is north / east of it; its UWI then starts S0 / W0 instead of 100. For surface locations it's our practice (no AER text found). | User |
| A27 | 2026-12-09 | **Page 1 order: chosen in a dialog** (the automatic WNH shows the wells; the drafter puts them in order). | No order rule found (25420 is the reverse of the drawing order; one job) | User |
| A28 | 2026-12-09 | **Overlapping strike areas: the most recent one**, changeable by hand (the client tells us). | Talha. Which date field says "most recent" is still to check in the database (`strike_region`). | User |
| A29 | 2026-12-09 | **The strike area is always written in its AER abbreviation** (RESTHA, BERLRW), not the full name. Database: `public.strike_region.abbreviati` (polygons; also `area_name`, `fsa_ind` F = field, `date` per area, e.g. LELAND 2025-11-01, SMOKY 2026-08-01). | Talha. Page 1s: `TOURMALINE HZ RESTHA 2-21-60-3` uses RESTHA although RESTHAVEN fits in 36; `CVE 100 HZ BERLRW`. Checked: the 102/5-1-57-2 bottom hole is inside SMOKY only. `strike_overlap_region` rows don't match their tract (not used for now). | User |
| A30 | 2026-12-09 | **The whole page 1 header is automated (`P1NAMES`)**, every part editable in one window before writing: **title** (as page 1 has it, or a preset: pad site and access road, well site, well centres (MSL), pad site (MSL), access road + pad site amendments); **one block per surface location** (where the wells are drilled from), in list order, joined by "&"; in a block **new wells first (blue), then existing (black)**; **DRILLED line** per block: WELL / WELLS by count; only existing wells: "EXISTING WELL(S) DRILLED …"; all one type: HORIZONTALLY / DIRECTIONALLY / VERTICALLY; mixed: no word + a note; the rest ("FROM A SURFACE LOCATION WITHIN THEORETIC") as page 1 has it; **LS line** per block; **county**. 102 / 103 follow the order set (first gets 102). Lines copy the look and gaps of page 1's lines; written as plain text, and the properties the fields used (Sur …, Mer, BH …, Strike Area, HZ or DD) are updated. One U undoes it. | Talha's 10 page 1 examples (2026-12-09): 25420, KAKWA two pads, KAKWA 1-9-61-4, SMOKY 9-14-56-2 (vertical), WHITECAP KAYBOBS (vertical), DEANNE (DD), KAKWA 16-32-61-5, KAKWA 15-12-61-7, CVE LELAND (100 / 102). | User |
| A31 | 2026-12-09 | **County line:** the `County` property; else the job's latest PLSR (job from the Job No. property or the folder, so it works when the drawing is elsewhere); else the drafter types it. Written as on the plans: "Municipal District of Greenview No. 16"; a name with COUNTY / DISTRICT kept as it is ("Clearwater County"). An empty County property is set from the PLSR (C14). | Talha. The plans mostly say "Municipal District of Greenview No. 16" (one says "Municipal District Greenview No 16"). | User |

### Open questions (WNH)
1. **Order of existing wells on a new page 1.** It's currently wellhead south to north, which matches 23022. Is there a rule, such as licence date?
2. **Deployment to `O:`** and the `acaddoc.lsp` load line. When, and who approves? (See the Overview and Deployment doc §6.3.)
3. **Merge to `main`**, or open a pull request?
4. Should header fitting (`WNH_FIT`) be turned on later, and at what minimum size?
5. **Well type (HZ / DD / vertical)**, parked 2026-11-27. Today one `HZ or DD` property applies to every line, so a mixed pad gets the wrong type on some lines. Vertical wells have no drill path, so WNH falls back to the BH properties, which only hold one well. Proposed fix: keep the property as the answer, add Notes warnings from the drill-path offset (≈0 m means vertical), allow a per-well type change in the window, then test on a real DD job and a real vertical job.

---

## B. Area Tables (discovery, 2026-11-26)

| # | Date | Decision | Why | Who |
|---|---|---|---|---|
| B1 | 2026-11-26 | Today is **discovery only**. No code changes to the area table routines. Findings are in `LISP/Area Tables - Discovery.md`. | The user: "today is the discovery phase"; build tomorrow | User |
| B2 | 2026-11-26 | Study the existing routines (ARTS, AWUW, IAT/IAL, FAT, DAREA, ERCB) and real jobs (26345, 23022, 26133, 23033, template) before designing anything | The tables already have working generators; we need to know what they do and where they go wrong | Claude |
| B3 | 2026-11-26 | Scope is the **five page 1 area tables**: Area Required, Disposition Areas, Timber Salvage, Upland/Wetland, Incidental Activities. Well coordinates, Road Use and Activity/Client tables are out of scope. | They're the ones calculated from area polylines | Claude |
| B4 | 2026-11-26 | Treat the routines' rules as the **spec**: ground ha = area / 10 000 / CSF² (CSF from `USERR1`); acres = ha × 2.4710538; ha to 0.001, ac to 0.01; length rounded up | It's what produced every table on the plans | Claude |
| B5 | 2026-11-26 | **Recommended** (not yet decided): build a read-only checker (`ATC`) first, rebuild later | Real jobs had stale and inconsistent values; a checker can't damage hand edits | Claude, pending the user |

| B6 | 2026-11-27 | **Hectares 3 decimals, acres stay 2 decimals** (no change to ARTS rounding) | Manager rule | Manager (Chase) / User |
| B7 | 2026-11-27 | Work on a **copy** of ARTS + the IG library in `LISP/Area Tables/`; O: stays untouched. Review in `LISP/Area Tables/ARTS Review.md`. | ARTS was updated in Sep 2026; improve it safely | User |

### Open questions (Area Tables)
See `LISP/Area Tables - Discovery.md` §7 (Q1–Q8): checker vs rebuild, total-acres convention, tolerance, the 23022 extension, hand-made rows, DAREA and CSF, Freehold scope, test jobs.

---

## C. Job Setup and full automation (2026-12-04)

| # | Date | Decision | Why | Who |
|---|---|---|---|---|
| C1 | 2026-12-04 | **One big tool made of pieces.** Each piece (job info, background data, WNH, Area Tables…) is also its own command. Pieces share information through the **drawing properties**. | Pieces can be used alone; no extra files to keep in step | User |
| C2 | 2026-12-04 | **Operator comes from the SharePoint Project Registry** (Firm), stored once in the drawing properties | The registry is where jobs are set up; Postgres doesn't hold the client | User |
| C3 | 2026-12-04 | The registry's LSD-SEC-TWP-RGE-MER is the **area of interest**, not the well location | User | User |
| C4 | 2026-12-04 | Build it as a **C# .NET DLL** (.NET 10, latest C#) | LISP can't reach SharePoint or Postgres; Civil 3D 2026 runs on .NET 10 | User |
| C5 | 2026-12-04 | First piece: **`JOBINFO`**. Job No. from the folder (`W:\2025\25475`), Operator from the registry. Writes the same `Job No.` / `Operator` properties as the CSF dialog. | Works with WNH and the title block without changing anything existing | User / Claude |
| C6 | 2026-12-04 | **Client list kept in the code** (`ClientNames.cs`), spelled exactly as the registry's Firm. `Client Name.ini` is not read or changed. | User: "have it in our code". Exact spelling stops wrong matches (Whitecap). | User |
| C7 | 2026-12-04 | **Don't touch anything existing.** No changes to `O:`, the CSF dialog, routines or load lines. `JOBINFO` only runs when typed. | Don't disrupt the drafters' flow | User |
| C8 | 2026-12-04 | Use the SearchRequestAutomation SharePoint login **read-only, for now**. Secrets live in `%APPDATA%`, never in git. | That login can also write, so IT should make a read-only one before drafters get it | User / Claude |
| C9 | 2026-12-07 | Job Setup moves to **its own repo**. Both READMEs are kept up to date with the complete setup. | It will grow into its own project | User |
| C10 | 2026-12-07 | **No new login from IT.** Keep using the SearchRequestAutomation SharePoint login, also for drafters. The code stays read-only (GET only). Replaces the "for now" in C8. | User decision | User |
| C11 | 2026-12-07 | **`JOBINFO` reads the Project Registry from a CSV on `O:`** (`O:\IGI\Cad Support\Project Registry\Project_Registry.csv`), written every 5 minutes by the user's Project Registry sync job. The SharePoint code and login are removed from Job Setup. Replaces C8 and C10. | A SharePoint secret on drafter PCs could be copied and used from anywhere, with write access to all of SharePoint. The CSV needs no secret; drafters only read a folder they can already see. | User / Claude |
| C12 | 2026-12-07 | **No more work on the client list.** Clients in the list fill in automatically; for any other client the drafter picks the Operator (or changes it later in the drawing properties). | The registry CSV is what matters; drafters can fix the rest | User |
| C13 | 2026-12-07 | **The PLSR is the main source** for the land, survey status and County: the latest XML in `W:\<year>\<job>\Job Info\Titles` (latest by `ReportRunDate` inside). No PLSR: the registry, then the drafter. | The PLSR is the most reliable, cleanest data | User |
| C14 | 2026-12-07 | **`County` property = the PLSR's Municipal District / County in capitals** (e.g. GREENVIEW NO. 16). Two municipalities: the drafter picks. | That's what goes on the plan | User |
| C15 | 2026-12-07 | **`JOBINFO` leaves the well location properties alone** (`Sur …`, `BH …`, `Mer`) | They are the well's location, not the job's land | User |
| C16 | 2026-12-07 | **Townships are drawn by the existing TWP**, driven by `JOBINFO` (fills its window, clicks Draw!). IntegratedGeomatics.dll is not changed. One row per township with its own Unsurveyed tick; the drafter can add or remove rows. Mixed survey status inside one township: the drafter decides. | Same drawing as drafters make today; TWP draws a whole township one way | User / Claude |
| C17 | 2026-12-07 | **Mixed township: the majority of its PLSR lands decides.** More unsurveyed lands → UNSURVEYED; more surveyed → surveyed. "Partly surveyed" and blank don't count. A tie, or no clear status → the drafter decides. Replaces "mixed → drafter decides" in C16. | How drafters do it today (Julienne, via Talha) | Julienne / User |

### Open questions (Job Setup)
1. ~~Operator names for clients not in the list yet.~~ Not needed (C12).
2. ~~C Group, Ramdar and Vesta aren't in the registry CSV.~~ Not needed (C12).
3. Can the Calcer's output be changed (data layers proposal in [Investigation/README.md](Investigation/README.md))?
