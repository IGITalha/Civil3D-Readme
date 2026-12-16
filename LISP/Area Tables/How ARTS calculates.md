# How the live ARTS calculates (read 2026-12-14)

Read from `O:\IGI\Cad Support\Visual LISP Development\Area Required Timber Salvage.lsp` (last changed 2026-09-17; not changed by us) and the library in `Integrated Geomatics-2027.lsp`. ARTS draws **3 tables**: Area Required, Disposition Areas, Timber Salvage. Upland/Wetland and Incidental come from other routines.

## Steps

1. Turns every layer off except the area layers; the drafter **selects** the area polylines.
2. Each polyline's **ground hectares** = polyline area ÷ 10,000 ÷ CSF². CSF = `USERR1` (it alerts if the drawing's `CSF` property doesn't match).
3. Polylines are grouped into **rows by layer**. Polylines with the same row name are **added together** (raw, before rounding).
4. Each row is rounded: **ha to 0.001**; **acres = the raw ha × 2.4710538146717, rounded to 0.01**. Length is rounded **up** to a whole metre.
5. **Total ha = sum of the rounded row ha. Total acres = total ha converted** (not the sum of the row acres). A "converted vs summed" check is in the code but turned off.

## Rows

| Layer | Area Required | Disposition / Timber |
|---|---|---|
| `Prop-WS` | Pad / Riser / Well Site (asked once per run) | same |
| `Prop-AR` | `<width> Access Road`, one row per width + **length** | Access Road (all widths in one row) |
| `Prop-RW` | `<width> Right-of-Way` + length | Right-of-Way |
| `Prop-Riser` | Riser Site | same |
| `Workspace`, `Workspace Log Deck`, `… Bank Stabilization`, `… Borrow Pit`, `… Temp Industrial Access` | not listed | TWS, Log Deck, Bank Stabilization, Borrow Pit, TIA |
| `Areas Linework-Road Allowance` | Road Allowance: **length only**, no area | not listed |

- **Width:** the first text (on any `Areas Linework-*` layer) found inside the road polyline.
- **Length:** every line / polyline on `Areas Linework-Text and Centreline` lying wholly inside the road (offset out 0.5 m), ÷ CSF.

## The splits

- **Disposition:** Within Existing = the area of `Areas Linework-Existing Disposition` polylines **wholly inside** the row's polyline (offset out 0.5 m). **Outside Existing = row − Within.**
- **Timber:** Existing Cut = the area of `Areas Linework-Existing Cut` polylines wholly inside. **New Cut = row − Existing Cut.**
- Each part is rounded on its own, so Outside + Within can differ from the row by 0.001 ha / 0.01 ac.
- A shape that **crosses** the row's edge is left out (Issues A2). With arcs, the outline is traced roughly (A4).
- Tourmaline Pipeline (no `Prop-WS`): Timber shows ha only, New / Existing / Total.

## Compared with our decisions (B8-B12)

| | Live ARTS | Ours |
|---|---|---|
| Row acres | from the **raw** ha | from the **rounded** ha (B9) |
| Total acres | **converted** from total ha | **sum** of row acres (B9) |
| Split | both parts rounded on their own | the smaller part measured, the other = row − part (B8) |
| Overlap | wholly inside only | exact overlap (B11) |
| Selection | drafter picks the polylines | read from the layers (like P1NAMES) |

## Read again with the Drafting Procedure Manual (2026-12-15, pad / well site, Area Required)

The manual's "Calculating Areas" pages (local copy, not in git) next to the live code. **The command has changed since the manual:**

| | Manual | Live code (2026-09-17) |
|---|---|---|
| Header pick | AREA REQUIRED FOR WELLSITE / PAD SITE / RISER SITE / ACCESS ROAD / RIGHT OF WAY | only **AREA REQUIRED** |
| Site type pick | Pad / Plant / Riser / Well Site | **Pad Site / Riser Site / Well Site** (asked once, when a `Prop-WS` is selected) |
| Pure pipeline (no `Prop-WS`) | - | asks Standard Pipeline / Tourmaline Pipeline (Timber table layout) |

**Before running ARTS (manual):** Crown or Freehold decides the layers. All shapes must be **closed** polylines (the manual: the main cause of wrong areas). Parts inside an existing disposition are drawn as their own closed polylines on `Areas Linework-Existing Disposition`. A road that changes width is **copied off to the side, cut into one closed polyline per width, each with its width text inside, ARTS run on the copies, then the copies deleted**: "you do not want broken up objects on your Prop layers for the main drawing … the Prop will show up in the access map". A centreline polyline goes on `Areas Linework-Text and Centreline` for the Length column; lengths add up.

**What the code really does (Area Required):**
- Only the polylines the drafter **selects** count (after it isolates the area layers). It doesn't check that they're closed: one missed = one row short.
- **Width** = the **first** text of any `Areas Linework-*` layer that is inside **or crosses** the piece (crossing polygon). With several texts, which is "first" is not defined. No text: the row is just "Access Road".
- Row label = the text as typed + "Access Road" (`20.00` → "20.00 Access Road"); pieces with the same text add up. Rows sort pad first, then by width text.
- **Length** = centreline pieces lying **wholly inside** the piece (0.5 m buffer) ÷ CSF, rounded **up** per row; a centreline crossing from one width piece into the next counts in **neither**, so drafters draw one per piece. Total length = sum of the rows (Road Allowance length included).
- **Road Allowance** (`Areas Linework-Road Allowance`): a row with length only, no area, sorted last.
- **CSF**: `USERR1`; alerts if the drawing property `CSF` differs.
- Arcs: traced with points, corners cut a little (A4).
- ARTS's Area Required has **no Existing / Extension pad rows**: those come from hand edits.

**The other two tables (read in full 2026-12-15):** `arts-get-timber-table-data` builds **Disposition Areas**: Outside Existing = row − `Existing Disposition` inside it, Within Existing = that disposition (an Existing Cut column is worked out but switched off). `arts-get-timber-salvage-table-data` builds **Timber Salvage**: New Cut = row − `Existing Cut` inside it, Existing Cut = that cut; Tourmaline Pipeline: ha only, New / Existing / Total. Both: each part rounded on its own, total acres converted from total ha, road widths in one Access Road row, Road Allowance left out.

**Rest of the manual's "Calculating Areas" (pp. 145-158, read 2026-12-15):**
- p145: a **block with all the area layers** exists to insert into older drawings (to find: its name / path).
- p152: when a road or R/W is cut into widths, **the centreline must be cut at the same places** (ARTS only counts centreline wholly inside a piece). "There can be slight glitches in rounding once the centreline lengths are broken up. If the checker disagrees on a distance you can always manually edit the table afterwards."
- p156-158: **Freehold** works differently: shapes go on `Areas Linework-Freehold` with a text inside naming the activity, only the Area Required table (TWS listed in it, often by hand). That's a separate command in the library ("Freehold Area Text"), not ARTS. Out of scope for now.
- Two `c:arts` exist: an older one inside `Integrated Geomatics-2026.lsp` and the live file; `acaddoc.lsp` loads the library first and the ARTS file after, so **the file's version is the one drafters run**.
