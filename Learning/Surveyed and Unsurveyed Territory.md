# Surveyed and Unsurveyed Territory

**In one line:** *surveyed* land has the township grid marked on the ground with survey posts; *unsurveyed* land has the grid only on paper (calculated), with nothing on the ground.

## First, the grid (ATS)

Alberta's land is divided into a grid, the **Alberta Township System (ATS)**:

| Piece | Size | Example |
|---|---|---|
| **Meridian** (W4, W5, W6) | The north-south starting lines. Ranges are counted west from each one. | W6 |
| **Range** | A column of townships, counted west from the meridian | Rge 7 |
| **Township** | About 6 × 6 miles (≈ 9.7 km). Counted north from the US border. 36 sections. | Twp 61 |
| **Section** | 1 × 1 mile (≈ 1.6 km). Numbered 1–36 inside the township. | Sec 6 |
| **Quarter** | A quarter of a section: NE, NW, SE, SW. 160 acres = **64.75 ha** | SE |
| **LSD** | Legal subdivision: a section split into 16. | LSD 3 |

The PLSR writes it as `W6-07-061-06-SE` = **SE 6-61-7 W6M** (meridian, range, township, section, quarter).

## Surveyed vs unsurveyed

| | **Surveyed** | **Unsurveyed** |
|---|---|---|
| What it means | Surveyors walked the grid long ago and set **posts (monuments)** at the section and quarter corners | The grid has **never been surveyed on the ground**. Its lines are **calculated** ("theoretical"). |
| The section lines are… | Real, legal boundaries, fixed by those posts | Lines on paper only |
| Road allowances | Yes: strips about **20.1168 m** (one chain) wide between sections, for roads | No |
| Where in Alberta | Mostly the settled south and centre (farmland) | Mostly the north and west: Crown land, forest. **Most of our wellsites.** |
| How common in our jobs | 102 quarters | **887 quarters** (PLSRs of 2025–2026 jobs) |

**Partly surveyed:** some of the quarter's boundaries were surveyed and others weren't.

## Where we see it

- **The PLSR** says it for each requested quarter: the *Survey Status* column (`Surveyed`, `Unsurveyed`, `Partly Surveyed`). That's how the drafter (and now `JOBINFO`) decides.
- **TWP** has the **UNSURVEYED TERRITORY** tick box:
  - not ticked → section lines on `Fabric-Section`, solid
  - ticked → section lines on `Fabric-Unsurveyed Section`, dashed (`HIDDENX2`), and it leaves out some of the lines and labels
- **The layer list** keeps them apart too: `Fabric-Section` (*Adjusted Surveyed Fabric*) vs `Fabric-Unsurveyed Section` (*Adjusted Unsurveyed Fabric*), and from DIDS `Dids-Section Surveyed` vs `Dids-Section Unsurveyed`.

So the plan shows the reader at a glance which boundaries are real and which are only calculated.

## Why it matters for a surveyor

In surveyed land you can measure from the posts. In unsurveyed land there are no posts to measure from, so position comes from **survey control** instead, such as **ASCMs** (Alberta Survey Control Markers). That's why the TWP window can also plot ASCMs (`ASCM no.`, **Plot ASCM**).

*To confirm with a surveyor or drafter:* exactly how ties are shown on our plans in each case. The company's **Crown Unsurveyed Territory** drafting procedure manual (kept locally, not in git) covers it.

## In JOBINFO

For each township, `JOBINFO` looks at the PLSR's quarters:
- all unsurveyed → ticks UNSURVEYED
- all surveyed → leaves it unticked
- mixed or partly surveyed → **yellow: the drafter decides**, because TWP draws the whole township one way.
