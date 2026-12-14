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
