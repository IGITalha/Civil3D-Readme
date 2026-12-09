# Civil 3D Page 1 Automation (IGI)

Tools and notes for automating page 1 of IGI wellsite plans in Civil 3D 2026: the well name header, area tables and job setup.

**Start here.** This file says where everything is and where we left off. Keep it up to date at the end of every working day.

## Where we left off (2026-12-09)

| Piece | Status | Next |
|---|---|---|
| **WNH** (Well Name Header, LISP) | Live on `O:` (picking version + Esc layer fix, 2026-12-04) | Drafter feedback; open questions in [DECISIONS.md](DECISIONS.md) §A |
| **WNH Auto** (`WNHAUTO`, LISP, 2026-12-08) | **Testing, main focus.** [LISP/WNH Auto.lsp](LISP/WNH%20Auto.lsp) finds every well with no picking and lists where it's **STUCK**, next to what page 1 says. Trial layers (DECISIONS A23, A24): `Drill Path - HZ/DD` (layer = type), `Topo-BH-Symbols` (optional; path end = bottom hole), `Topo-WC-Future`, `Topo-WH-Existing` (existing wellheads, named from the AER data: A25, 2026-12-09). Helpers: `WNHLAYERS`, `WCFUTURE`. Surface LS in the report. LS from the official `ats_lsd` polygons (brought in by `JOBINFO`), else section labels. **Pass:** 26104, 26045, 26012, 25475. Load Well Name Header.lsp first. | See **Pick up here** (WNHAUTO first). Results per job in [Investigation/README.md](Investigation/README.md#from-testing-wnhauto-recommendations-not-decided) |
| **Area Tables** (LISP) | Discovery done, ARTS review on a copy | See [LISP/Area Tables - Discovery.md](LISP/Area%20Tables%20-%20Discovery.md) |
| **Job Setup** (C# DLL, `JOBINFO`), own repo [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup) | **Works in Civil 3D, not deployed.** Fills the drawing properties from the registry CSV on `O:` (C11). County and townships from the latest PLSR, drawn with TWP (C13–C17). **Background data done (2026-12-08, `bin\Test9`):** the window lists every data set in `postgis20` (backups hidden); each comes in on its import profile's layer with its object data; DIDS then runs `DIDSLAYERS`. Tested: wells (bottom hole, surface hole, well bore, 13 each) and DIDS (44). | See **Pick up here** below |
| **Full automation** (investigation) | Drafters' background data steps written down (query, SDF, profile, `DIDSLAYERS`); company layer list saved in [Standards/](Standards/README.md) | Watch one DIDS import: the "create object data" step |

### Pick up here

**Today (2026-12-09): finish the WNHAUTO automation.** Start with 25420:
- **Test18:** fixed the existing wells, "&", LS 8 and county written invisibly (position "no value") on the template page 1 (it has no "&" to measure).
- **Test17: title from dispositions + check report.** First tests on 25420: the header ran into the ELEVATIONS / LEGEND boxes (existing page 1 and the template page 1). Next: run Test17, send the Report tab and the "lines written" list.
- **Built today: template option** (A32, `bin\Test16`, not tested yet): page 1 with lines deleted borrows them from `Well Site.dwt` (read-only, never saved); no page 1 at all → pick one of the template's page 1 layouts and it's copied in. Test: new session, NETLOAD `bin\Test16`, `P1NAMES` on (1) an intact copy of 25420, (2) a copy with page 1 lines deleted, (3) a copy with page 1 deleted.
- **Built today (later): `P1NAMES` stage 2 = the whole header** (A30, A31; `bin\Test12`, not tested yet): title presets, blocks by surface location, DRILLED lines, county from property / PLSR / typed, preview, Write. Test on a copy of 25420 first.
- **Built today: `P1NAMES` (stage 1) in the Job Setup DLL** (`bin\Test10`). **25420: PASS** (all 6 names and both LS lines = page 1). The automatic WNH with the database (LSD, road allowance, strike area, existing well names, 100/102); shows the names next to page 1, order in a window; writes nothing yet. Test on 26104, 26045, 26012, 25475, then stage 2 (write page 1), then the area tables in the same DLL. Drafting standard: one polyline per path on `Drill Path - HZ/DD`, well centre symbol on its end, vertical = WC + BH symbol, `Topo-WC-Future`, `Topo-WH-Existing`, Operator property.
- **Decided today:** road allowance = the LSD to the north / east (A26); page 1 order in a dialog (A27); overlapping strike areas = the most recent (A28). Proposed: move WNHAUTO into the DLL (data from `postgis20`: existing well names by licence, `ats_lsd` for any point, strike areas), with a 5-point drafting standard. Waiting for Talha's go-ahead and the command name.
- **Found:** drafters' old AER imports have no well name (`surface_hole`: `licence`, `compname`, `surfloc`…; `bottom_hole`: `uwi`, `keylistwel`, `pool`, `operator`; survey lines: none), so a LISP can't copy the AER name. `JOBINFO` reuses an old table of the same name and the new points get empty columns.
- **Built today, to test:** existing wells named from the AER data (A24 + A25, option B). On a copy of 25420: `JOBINFO` with `surface_hole`, `bottom_hole`, `well_bore` and `ats_lsd`; `WNHLAYERS`; move both existing wellheads to `Topo-WH-Existing`; `WNHAUTO`. Expect `TOURMALINE 102 HZ SMOKY 5-1-57-2` and `TOURMALINE SMOKY 8-1-57-2` (note: AER says HZ). If a wellhead finds no surface hole within 5 m, note the distance.
- **Road allowance rule:** 3 of the 4 new well centres sit in the range line road allowance (outside every `ats_lsd` polygon); page 1 calls all 4 LS 5-6-57-1. Ask a drafter how the LS is chosen then. Until there's a rule, WNHAUTO should say "in the road allowance between LS … and LS …" and stop, not fall back to the section labels.
- **`ats_lsd` coverage:** `JOBINFO` brings in only the PLSR lands + 200 m, so bottom holes 1.5–3 km away aren't covered. Proposal: bring `ats_lsd` in for the whole townships in the list (Job Setup repo).
- **Page 1 header not found** on 25420 (known since the tester round).
- Then: the KAKWA 5-12-64-10 job (move the hidden future well, give its job number), 23022, the rest of the tester jobs; check `WCT` after the layer moves; page 1 order rule.
- On hold: the DRILLED line wording and several surface blocks (Talha will look at plans); Freehold.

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
