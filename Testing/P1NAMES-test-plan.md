# P1NAMES test plan

**Goal:** about 25 jobs covering every kind of page 1, so we can trust `P1NAMES` and move on to the area tables.

**Rules:**
- Work only on **copies** in Practice Job, never in the W: job folders.
- Use **signed jobs**, so the signed page 1 PDF is the expected answer.

**Each test:**
1. Open a new Civil 3D session and NETLOAD the latest build (now `bin\Test27\IGI.JobSetup.dll`).
2. Run `WNHLAYERS`. Move the drill paths, bottom holes, future well centres and existing wellheads onto their layers.
3. Run `P1NAMES`. Compare it with the signed page 1.
4. Mark the result: **PASS**, or **FAIL** with the Report tab and a screenshot of the signed page 1.

## A. Re-run the jobs that already passed (with the latest build)

| # | Job | What it checks | Result |
|---|---|---|---|
| 1 | 25420 | 6 wells, two surface locations, road allowance, existing wells | |
| 2 | KAKWA two-pad | licensed numbers (102 / 103), existing wells named like new ones, county | |
| 3 | Cenovus BERLRW | Cenovus "100", 4 HZ, a found wellhead off the pad | |
| 4 | RESTHA / SMOKY (MSL 231046) | 6 existing wells, existing 5-31 + new 102/5-31, lone bottom holes far away | |
| 5 | KAKWA 4-23-61-7 pad | bottom hole on an LSD line (15-12, ATS Lines), licensed | |
| 6 | KAKWA DD job (3-6-61-7) | single-LINE drill path, DD in the name | |
| 7 | 26104 | passed with the LISP; check with P1NAMES | |
| 8 | 26045 | passed with the LISP | |
| 9 | 26012 | passed with the LISP | |
| 10 | 25475 | passed with the LISP | |
| 11 | 26345 | the first job we used (page 1 automation) | |

## B. New jobs: one per scenario

Pick a signed job that has each of these and write its number in.

| # | Scenario | What it checks | Job | Result |
|---|---|---|---|---|
| 12 | One vertical well (no drill path) | vertical naming, no HZ / DD | | |
| 13 | DD well from a pad, bottom hole in another LSD | DD in the name, "directionally drilled" line | | |
| 14 | Mix of HZ and DD on one pad | the DRILLED line wording | | |
| 15 | Two wells ending in the same LSD (100 + 102) | numbering | | |
| 16 | Three or more wells in one LSD (102, 103, 104) | numbering with no gaps | | |
| 17 | Someone else's well already in our bottom hole LSD | the numbering continues after theirs | | |
| 18 | Amendment to an existing pad (MSL / LOC amendment) | title builder, existing wells on the pad | | |
| 19 | Access road + pad (MSL + LOC numbers) | title builder | | |
| 20 | Well centre in a road allowance | LSD to the north / east (A26) | | |
| 21 | A different client: Whitecap or Acerta | client style (short form, no 100, existing not listed) | | |
| 22 | Another Cenovus job | "100" shown, existing not listed | | |
| 23 | Future well centres on the pad | `Topo-WC-Future` skipped | | |
| 24 | Wells crossing into another township or meridian | LSD / township lookup | | |
| 25 | Strike area boundary (bottom holes in two strike areas) | the right abbreviation for each | | |
| 26 | No page 1 in the drawing (deleted) | the template page 1 is brought in and filled (read-only template) | | |
| 27 | Page 1 header lines deleted, layout kept | lines borrowed from the template | | |
| 28 | Long well names (near 36 characters) | name length, short form | | |
| 29 | A job with no `ATS Lines` | falls back to `ats_lsd` | | |
| 30 | No `Prop-WS` pad outline | every wellhead counted, with a note | | |

**Done when:** every row is PASS, or a FAIL that is explained and fixed. Then we start the area tables.
