# Area tables: layer patterns in real drawings (2026-11-30)

Why ARTS sometimes misses road widths, stockpiles and extensions, and what the drawings actually contain. Based on 8 copied drawings in `Practice Job/Area Tables Test/` (23022 R9, 23033 R2, 26099, 26133 R2, 26164, 26182 R3, 26335, 26345). Nothing on W: was opened.

Proposal for Chase (problems, layer standard, scenarios, decisions): [Area Tables: Problems and Proposed Layer Standard](https://claude.ai/artifact/Mo3KhAs6sAGnNtozRrUQkQ).

Drafter-facing guide written from these findings: [ARTS: How to Get the Area Tables Right](https://claude.ai/artifact/455aRdmcacbqsee6sTdLsZ).

## What the drafters told us (user, 2026-11-30)

1. **Some plans sit inside an existing disposition.** A plan can be used to acquire a footprint and to license a well on ground that is already disposed (26099). Then everything is "Within Existing" even though nothing is drawn.
2. **Extensions use two layers:** the client's old pad is on `Dids-Activities-Leases`, the full new pad is on `Prop-WS`.
3. **ARTS sometimes doesn't get the road width (10.00, 15.00…) and doesn't know stockpiles.**

The drawings confirm all three.

## Finding 1: road width and length come from a layer that is always empty

How ARTS names a road row (`arts-get-area-prefix`, `arts-get-area-length`):
- **Width** = the **first** text (TEXT or MTEXT) that crosses the road outline, on **any** `Areas Linework-*` layer.
- **Length** = the lines / polylines on `Areas Linework-Text and Centreline` inside the road + 0.5 m, ÷ CSF.

In the drawings:

| | Result |
|---|---|
| `Areas Linework-Text and Centreline` | **Exists in all 8 drawings, has 0 objects in all 8** |
| Width text inside any road on `Areas Linework-*` | **None** in any drawing |
| Where the real width labels are | `10-Text-Legal`, `10-Text-Not Legal`, `Topo-Text` (e.g. `10.00 Tourmaline A/R`) |

So the width and centreline are set up by hand just before running ARTS, and deleted after (issue C4). If a drafter forgets, or puts the text on another layer, the row prints as plain "Access Road" and the length is `???`.

Other ways the width goes wrong:
- **Any** `Areas Linework-*` text counts, so a label like `AR Ex Cut AREA = 0.200 ha (0.49 Ac.)` (26099, on `Areas Linework-Existing Cut`) would become the row name if it crosses the road.
- MTEXT with formatting (bold, font, stacked) returns its format codes, e.g. `{\fArial|b1;10.00}`, so the row name is garbage.
- Two texts in one road: ARTS takes whichever it finds first (A5).
- One road polyline with two widths needs to be **split** into one polyline per width, or both widths land in one row.

## Finding 2: there is no stockpile layer

- No drawing has a stockpile layer. ARTS knows only `Workspace`, `Workspace Log Deck`, `Workspace Borrow Pit`, `Workspace Bank Stabilization`, `Workspace Temp Industrial Access`.
- Stockpiles are drawn on `Workspace`, so ARTS calls them **TWS** and the rows are renamed by hand (26182).
- `Workspace-Label` text is not consistent: `TWS`, `IA1`, `5x228`, `30x60`. No drawing has the word "stockpile" on it.

## Finding 3: the Dids layers already hold the existing dispositions

`Dids-Activities-Leases`, `Dids-Activities-RW` and `Dids-Activities-Other` are the existing dispositions. Measuring the overlap with them reproduces the hand-typed numbers on the sample extension (26182 R3):

| | Measured from Dids layers | Issued table |
|---|---|---|
| Lease polyline fully inside `Prop-WS` | 1.437 | **Pad Site (Existing) 1.436** |
| `Prop-WS` minus that lease | 2.716 | **Pad Site (New) 2.717** |
| `Prop-WS` inside any Dids shape | 1.616 | **Pad Within Existing 1.617** |
| Stockpile inside `Dids-Activities-RW` | 0.022 | **Stockpile Within 0.022** |
| `Prop-AR` inside any Dids shape | 0.786 | Road Within 0.759 ❓ (not matched) |

Other drawings:

| Drawing | Dids pattern |
|---|---|
| 23022 R9 | Extension: lease **1.434** fully inside `Prop-WS` 3.808, plus 0.575 in RW |
| 23033 R2 | Pad overlaps a 3.999 lease by 3.952 (amendment) |
| 26345 | Road inside Dids **0.044** = table Within 0.044. But the drawn `Existing Disposition` is an **exact copy of the road** (0.064) and the drawn `Existing Cut` is an **exact copy of the pad** (3.451), so ARTS would print the wrong numbers. |
| 26099 | Dids overlap is only 0.190 (RW), but the table says the whole site (pad, road, borrow pit) is Within Existing. This is the "footprint / licensing" case: the disposition isn't in the Dids data. |
| 26133, 26164 | No overlap with any Dids shape |

**Off by 0.001:** the 1.436 vs 1.437 and 2.716 vs 2.717 gaps are rounding (the table rounds the new part, then takes the rest).

**Caution:** the Dids data can be old or missing the newest dispositions (26099). It's a strong default, not the truth.

## Finding 4: the existing layers are unreliable

| Problem | Drawings |
|---|---|
| Not drawn at all, numbers typed by hand | 23022, 26133, 26182 |
| Drawn, but a copy of the component (meaningless) | 26345 |
| Drawn and correct | 23033 (except A2), 26099 pad, 26164, 26335 |

## Proposed solutions (not built yet)

| # | Fix | Solves | Effort |
|---|---|---|---|
| S1 | **Width:** if no width text is found, read the leading number of the A/R label inside the road on any layer (`10.00 … A/R`); if still nothing, **ask** ("Width for highlighted road?"). Strip MTEXT codes. Only accept text that looks like a width (`10.00`, `Variable Width`). | Missing 10/15, garbage row names | Small |
| S2 | **Length:** if no centreline is found, say so clearly and let the drafter pick one, instead of printing `???` | Missing lengths | Small |
| S3 | **Stockpile layer:** add `Workspace Stockpile` to the template and to ARTS (same as Log Deck / Borrow Pit) | Stockpile shown as TWS | Small (needs a CAD-standards yes) |
| S4 | **Extension mode:** when a `Dids-Activities-Leases` polyline lies inside `Prop-WS`, ask "Extension? Existing pad = this lease" and split into Pad Site (Existing) / (New) | Hand split (A11) | Medium |
| S5 | **Within Existing from Dids:** offer to measure the overlap with `Dids-Activities-*` using the true intersection (AutoCAD regions), not the "wholly inside" rule | Hand typing, A2, C5 | Medium |
| S6 | **"Whole site within existing" switch** for footprint / licensing plans | 26099 case | Small |
| S7 | **Warnings:** an existing shape identical to a component (26345), duplicate polylines (26164), components with no width / length | Silent wrong numbers | Small |

Suggested order: S1 + S2 + S7 (quick wins drafters feel right away), then S3 (needs approval), then S4 + S5 together (both need the true-overlap code).

## Built in our copy (2026-11-30), not deployed

In `LISP/Area Tables/Area Required Timber Salvage.lsp` (local copy, not on O:):

| Fix | How it works now |
|---|---|
| **S1 width** | Reads width text only from `Areas Linework-Text and Centreline`, strips MTEXT codes, and accepts only real widths (`15.00`, `15`, `15m`, `Variable Width`). If none is found, it **highlights the road and asks**, suggesting the nearest A/R label within 30 m (Enter accepts it). Two different widths in one road → warning to split it. Area labels can't become a row name any more. |
| **S2 length** | No centreline → length **blank** (not 0) + warning with the area ÷ width estimate. A centreline more than 15 % (and more than 5 m) off area ÷ width → warning. |
| **S3 stockpile** | `Workspace Stockpile` layer → "Stockpile" row in all tables. Does nothing until the layer is added to the template. |
| **S4 extension (simple)** | A `Dids-Activities-Leases` polyline wholly inside `Prop-WS` (0.5 m tolerance, and smaller than the pad) → asks once "Split into Pad Site (Existing) / (New)? <Yes>". Existing = lease area (rounded), New = pad − Existing, so they add up to the pad exactly. Only the Area Required table splits; Disposition and Timber keep one Pad Site row, like the issued plans. |
| **S7 warnings** | Shown together in one alert at the end (and on the command line): two identical polylines selected; more than one `Prop-WS` selected; an existing shape that is an exact copy of a component; an existing shape crossing a component edge (only flagged when some corners are more than 0.5 m inside it, so shapes that just touch the edge aren't flagged). |
| Typo | "Timer" → "Timber" |

**Tested:**
- Width reading, MTEXT stripping, the inside/outside test and the length warnings were unit-tested in the AutoCAD console. All pass.
- The whole file loads with no syntax errors.
- The full ARTS run **can't** be tested in the console (it has no ActiveX / `vla-*`, and the original ARTS uses that too). It needs a test in Civil 3D.

**Expected in Civil 3D** (predicted by running the same rules on the drawing data):

| Copy in `Practice Job/Area Tables Test/` | What ARTS should do |
|---|---|
| 26182 R3 | Asks to split: old lease **1.437** → Pad Site (Existing) 1.437, (New) 2.716. Asks the road width, suggesting the nearest A/R label. |
| 23022 R9 | Asks to split: old lease **1.434** → Existing 1.434, New 2.374 |
| 23033 R2 | Warning: an Existing Cut shape crosses the edge of the access road (the A2 case) |
| 26345 | Two warnings: Existing Disposition is a copy of the road, Existing Cut is a copy of the pad |
| 26164 | Window-select all three pads → "More than one Prop-WS" warning |
| Any drawing | No width text → asks for the width; no centreline → blank length + warning |

**Still to do (the best solution):** S5. Measure the **true overlap**, using AutoCAD regions (REGION + INTERSECT), instead of "wholly inside". That fixes A2 properly and lets ARTS fill Within Existing straight from the Dids layers (26182 matched to ±0.001). S6 ("whole site within existing") goes with it.

## Questions for Chase / senior drafters

1. Can we add a `Workspace Stockpile` layer to the template?
2. Is the Dids data good enough to fill **Within Existing** by default, with the drafter checking it?
3. For extensions, is the existing pad **always** the `Dids-Activities-Leases` polyline inside the new pad?
4. For footprint / licensing plans (26099), is the whole site always Within Existing?
