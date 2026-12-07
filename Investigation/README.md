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

**Open questions**
- ~~Where does the operator name come from?~~ The SharePoint Project Registry (Firm). Built as `JOBINFO`, see [Civil3D-JobSetup](https://github.com/Integrated-Geomatics-Inc/Civil3D-JobSetup).
- Which tables do you tick for a wellsite job, and how do you limit them to the pad (query area)?
- Does the data go in as live Map layers, or is it exported/imported (SDF, `MAPIMPORT`) onto `ERCB Wells - Directional_Lines`, `well_bore`, `bottom_hole`?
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
