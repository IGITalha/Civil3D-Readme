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
