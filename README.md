# Civil 3D Page 1 Automation (IGI)

Tools and notes for automating page 1 of IGI wellsite plans in Civil 3D 2026: the well name header, area tables and job setup.

**Start here.** This file says where everything is and where we left off. Keep it up to date at the end of every working day.

## Where we left off (2026-12-07)

| Piece | Status | Next |
|---|---|---|
| **WNH** (Well Name Header, LISP) | Live on `O:` (picking version + Esc layer fix, 2026-12-04) | Drafter feedback; open questions in [DECISIONS.md](DECISIONS.md) §A |
| **Area Tables** (LISP) | Discovery done, ARTS review on a copy | See [LISP/Area Tables - Discovery.md](LISP/Area%20Tables%20-%20Discovery.md) |
| **Job Setup** (C# DLL, `JOBINFO`) | Works in Civil 3D (2026-12-04), not deployed. **Own repo since 2026-12-07:** [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup) | Registry CSV on `O:` (no secret, C11). **County and townships from the PLSR; draws the townships with TWP (C13–C17). Tested in Civil 3D 2026-12-07: works.** | **DIDS from the database tested in Civil 3D 2026-12-08: works.** **New window and every data set in the database (layer from the company import profiles): tested in Civil 3D 2026-12-08 (`bin\Test9`), works.** **Today (2026-12-08): fractional township drawn as unsurveyed** (TWP fails; solve it in our DLL, don't touch TWP). Release the sync job v2.1.0 |
| **Full automation** (investigation) | Drafters' background data steps written down (query, SDF, profile, `DIDSLAYERS`); company layer list saved in [Standards/](Standards/README.md) (not pushed yet) | Watch one DIDS import: the profile file and the "create object data" step |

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
