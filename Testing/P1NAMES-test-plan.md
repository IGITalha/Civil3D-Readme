# P1NAMES test plan

**Goal:** 20 jobs covering every kind of page 1, so we can trust `P1NAMES` and move on to the area tables.

**Rules:**
- Work only on **copies** in Practice Job, never in the W: job folders.
- Use **signed jobs**, so the signed page 1 PDF is the expected answer.

**Each test:**
1. Open a new Civil 3D session and NETLOAD the latest build (now `bin\Test29\IGI.JobSetup.dll`).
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

## B. New jobs: one per scenario (9)

Pick a signed job that has each of these and write its number in.

| # | Scenario | What it checks | Job | Result |
|---|---|---|---|---|
| 12 | One vertical well (no drill path) | vertical naming, no HZ / DD | | |
| 13 | HZ and DD on the same pad | DD in the name, the DRILLED line wording | | |
| 14 | Three or more wells in one LSD (100, 102, 103) | numbering with no gaps | | |
| 15 | Someone else's well already in our bottom hole LSD | the numbering continues after theirs | | |
| 16 | Amendment to an existing pad (MSL / LOC amendment) | title builder, existing wells on the pad | | |
| 17 | Access road + pad (MSL + LOC numbers) | title builder | | |
| 18 | Well centre in a road allowance | LSD to the north / east (A26) | | |
| 19 | A different client: Whitecap or Acerta | client style (short form, no 100, existing not listed) | | |
| 20 | Page 1 deleted | the template page 1 is brought in and filled (read-only template) | | |

**Extra, if there's time:** wells in two townships or meridians, two strike areas, future well centres, long names (near 36 characters), no `ATS Lines`, no `Prop-WS` outline.

**Done when all 20 jobs PASS** (or a FAIL is explained and fixed, then re-run to PASS). Then we start the area tables.
