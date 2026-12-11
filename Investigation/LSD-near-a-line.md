# Open issue: the LSD for a well close to an LSD line

**Status:** open. Talha will ask someone who knows the calc and survey side, then we build the rule.

## The problem

When a well centre or bottom hole is within a few metres of an LSD line, the automation (`P1NAMES`) can pick the wrong LSD. Our three sources of LSD lines don't agree by that much:

| Source | Where | What it follows | Limit |
|---|---|---|---|
| `igi.ats_lsd` | database | the section fabric | 1 to 2 m off the calc'd lines |
| `Fabric-Quarter` | drawing | same lines as the database | same |
| `ATS Lines` | drawing, drawn by the calc person | the calculated lines (more accurate) | only **section and quarter lines**; the LSD lines inside a quarter (e.g. LS 3 / LS 4) aren't drawn |

## Examples

- **KAKWA 4-23-61-7, bottom hole 15-12:**
  - 1.55 m into LS 15 by the calc'd quarter line; 0.22 m inside LS 14 by the fabric (the two are 1.8 m apart).
  - The client and the licence say 15-12.
  - **Fixed:** the line between LS 14 and LS 15 is a quarter line, so the calc'd line decides (A42).
- **PECO, well centre of 1-23-47-16:**
  - About 3 m inside LS 3 by the fabric; the signed plan says **LS 4**.
  - The LS 3 / LS 4 line is inside a quarter, so there's no calc'd line to check against.
  - **Not solved:** the automation adds a CHECK note and the drafter fixes it by hand.

## Questions to ask

1. How does the calc person (or drafter) decide the LSD for a point close to an LSD line inside a quarter?
2. Are LSD lines worked out from the calc'd section and quarter lines? For example, by splitting each quarter in half each way, or by another rule (proportional, ATS rules)?
3. Is there a command or tool that draws the LSD lines from the calc?
4. How far apart can the fabric and the calc'd lines be? Is 1 to 3 m normal?
5. When the client gives the LSD (the bottom hole in the survey request), is that always the final answer?
6. Related: what are the rules behind the road allowance widths (e.g. 20.12 m)?

## What the automation does for now

1. **Licensed well:** the licence's LSD (A41).
2. **Within 10 m of a section or quarter line:** the calc'd `ATS Lines` decide (A42).
3. **Within 10 m of an LSD line inside a quarter, or no `ATS Lines` in the drawing:** `ats_lsd`, with a **CHECK** note. The drafter compares it with the client's LSD.

## Answers (fill in)

- 
