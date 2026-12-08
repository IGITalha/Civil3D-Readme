# Civil 3D Page 1 Automation (IGI)

Tools and notes for automating page 1 of IGI wellsite plans in Civil 3D 2026: the well name header, area tables and job setup.

**Start here.** This file says where everything is and where we left off. Keep it up to date at the end of every working day.

## Where we left off (2026-12-08, paused)

| Piece | Status | Next |
|---|---|---|
| **WNH** (Well Name Header, LISP) | Live on `O:` (picking version + Esc layer fix, 2026-12-04) | Drafter feedback; open questions in [DECISIONS.md](DECISIONS.md) §A |
| **Area Tables** (LISP) | Discovery done, ARTS review on a copy | See [LISP/Area Tables - Discovery.md](LISP/Area%20Tables%20-%20Discovery.md) |
| **Job Setup** (C# DLL, `JOBINFO`), own repo [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup) | **Works in Civil 3D, not deployed.** Fills the drawing properties from the registry CSV on `O:` (C11). County and townships from the latest PLSR, drawn with TWP (C13–C17). **Background data done (2026-12-08, `bin\Test9`):** the window lists every data set in `postgis20` (backups hidden); each comes in on its import profile's layer with its object data; DIDS then runs `DIDSLAYERS`. Tested: wells (bottom hole, surface hole, well bore, 13 each) and DIDS (44). | See **Pick up here** below |
| **Full automation** (investigation) | Drafters' background data steps written down (query, SDF, profile, `DIDSLAYERS`); company layer list saved in [Standards/](Standards/README.md) (not pushed yet) | Watch one DIDS import: the "create object data" step |

### Pick up here

1. **Next: fractional unsurveyed township.** TWP fails on it; `JOBINFO` skips it with a message for now. Solve it **in our DLL**, don't touch TWP. Details in the Job Setup README ("TWP bug", "Still to do"). Talha to show the job where it went wrong.
2. **New layers' look** (waiting on the CAD manager, not blocking). Missing layers are created with AutoCAD defaults. Ask: *"Which one is the master for layers: `Cad Standards folder\Well Site.dws`, `Well Site.dwt`, or the layer list you sent me?"* Then copy only missing layers from it; never change existing ones.
3. Later: build to `bin\Release`; `settings.json` (database login) onto drafters' PCs; release the sync job v2.1.0.
4. Push this repo when Talha says so (local commits not pushed yet).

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
