# Drafting standard for P1NAMES (automatic page 1 header)

`P1NAMES` writes the page 1 header (well names, DRILLED line, LS line, county) by **reading the drawing**. It can only read what is drawn the same way on every job, so this page says what goes on which layer, and why.

**Status:** trial (2026-12). The rules behind it are in [DECISIONS.md](../DECISIONS.md), A23 to A42.

## Before you start

1. **Run `WNHLAYERS`.** It creates the layers below that the drawing doesn't have yet, and leaves existing layers alone.
2. **Set the drawing properties:**
   - **Operator** = the client, e.g. TOURMALINE or CVE. The client decides the style: whether 100 is shown, and whether existing wells are listed.
   - **Coordinate system:** UTM83-11 or UTM83-12 (`MAPCSASSIGN`).

   Why: the names and the database lookups depend on them.

## The layers

| Layer | What goes on it | Why |
|---|---|---|
| **Drill Path - HZ** | The drill path of each **horizontal** well: **one** polyline (or one straight line) from the well centre to the bottom hole. | The layer gives the type (HZ). One object = one well. |
| **Drill Path - DD** | The same, for each **directional** well. | The layer gives the type (DD). DD always goes in the name. |
| **Topo-WC-Symbols** | The well centre symbol, **only at the pad end** of each new well. | It tells which end of the path is the well centre. |
| **Topo-BH-Symbols** | The bottom hole symbol, **at the far end** of each path. For a vertical well, on the well centre. | It marks the bottom hole. A well centre with a bottom hole symbol on it and no path = a vertical well. |
| **Topo-WC-Future** | Future well centres (not on this plan). | They are skipped, so they don't end up on page 1. |
| **Topo-WH-Existing** | **Every** existing (drilled) wellhead on the pad. | Each one is matched to its AER licence, named, and its number (100, 102 …) is counted as taken. |
| **Prop-WS** | The pad footprint, as **one closed polyline**. | It decides what is "on the pad". Wellheads and bottom holes outside it are ignored as topo. |
| **ATS Lines** | The calc'd section and quarter lines (drawn by the calc person). | Near a quarter or section line, these decide the LSD, because they are more accurate than the database. |

The old **Drill Path** layer must be **empty**: move every path to `- HZ` or `- DD`.

## Drill paths: do and don't

- **Do:**
  - **one polyline per well.** If it was drawn in pieces, `JOIN` them.
  - **one straight LINE** is fine too (it counts as a whole path).
  - **start the path on the well centre symbol** and **end it on the bottom hole symbol**, snapped. The ends must be within 1 m of their symbols, and the bottom hole symbol within 0.5 m of the path's end.
- **Don't:**
  - **old 2D / 3D polylines**: convert them with `CONVERTPOLY` or `PEDIT`.
  - **pieces meeting away from the well centre**: `P1NAMES` stops and asks you to join them.
  - **a well centre symbol at both ends**: it can't tell which end is the pad, so it stops.
  - **two symbols stacked on the same spot** (e.g. a well centre block hidden under the bottom hole symbol). On screen they look like one, but P1NAMES sees both. **One symbol per spot.** To check a spot: set `SELECTIONCYCLING` to `2` and click it; a list pops up if there's more than one object there. *Why:* KAKWA 1-9 / 8-9 (2026-12-11) were stuck for exactly this.
  - **a bottom hole symbol 0.5 to 5 m off the path's end**: it stops and asks which one is right.

## Existing wells

- Draw **every** wellhead on the pad, even old ones, on `Topo-WH-Existing`. If one is missing, its well is missing from page 1 and its number isn't counted.
- The name comes from the AER data, not the drawing. The wellhead must be within 15 m of the AER surface hole.
- Existing wells are **listed** only for clients that list them (Tourmaline). For everyone else they are only **counted** for numbering.
- A found wellhead **off the pad** (outside `Prop-WS`) is fine: it is ignored.

## What you don't draw (P1NAMES works it out)

- **LSD:** from the official grid. Near a quarter or section line, the `ATS Lines` decide. A licensed well uses its licence.
- **Road allowance:** the LSD to the north or east.
- **Strike area:** the AER abbreviation; the most recent one where two overlap.
- **100 / 102 / 103:** counts every well in the LSD, anyone's, with no gaps. Licensed wells keep their AER number.
- **County:** from the County property, or the job's PLSR.

## After running P1NAMES: the window

- **Red box at the top: things to fix in the drawing.** Each one says what's wrong and where. **Zoom to it** closes the window and zooms to the spot; fix it and run `P1NAMES` again (your title, county and DRILLED lines are kept). **Re-check drawing** reads the drawing again without closing. You can also write page 1 without fixing them: the wells with a problem are left off. It's your call.
- **Wells:** drag `≡` (or use ▲ ▼) to set the page 1 order; 102 / 103 follow it. You can type over a name; it's marked "typed in".
- **CHECK** notes (under a well): it decided something it isn't sure of, for example a point close to an LSD line inside a quarter. Compare it with the client's information.
- **Good to know:** information only, e.g. "wellhead outside the pad: ignored".
- **Write on to Page 1:** writes the header, then it follows your cursor on page 1: **click where it goes** (Enter or Esc leaves it where the old header was). `U` undoes it.
