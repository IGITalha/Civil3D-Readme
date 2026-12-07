# Standards

## Civil 3D Layer List

[Civil 3D Layer List.csv](Civil%203D%20Layer%20List.csv): the company's 142 standard layers (name, colour, linetype, lineweight, plottable, description). **From the CAD manager, received 2026-12-07.** Kept exactly as sent.

**Use it as the reference** for any tool that reads or writes layers (WNH, Area Tables, Job Setup background data). Check layer names here before building a rule on them.

### Rows to check with the CAD manager

These rows are missing a value, so their columns are shifted in the file. Not corrected, because we don't know the missing value.

| # | Layer | What's wrong |
|---|---|---|
| 130 | Topo-Wetland | No colour; linetype `IGI-Continuous` is in the Color # column |
| 133 | Wipeout | No colour; linetype `Continuous` is in the Color # column |
| 139 | Workspace-Hatch-outsideDisposition | No colour; linetype `Continuous` is in the Color # column |
| 140 | Workspace-Hatch-withinDisposition | No colour; linetype `Continuous` is in the Color # column |

### Layers that matter for the background data (Job Setup)

| Layer | Description in the list |
|---|---|
| `Dids-Activities-Leases` | Lease boundaries from Dids Shape Files |
| `Dids-Activities-RW` | R/W boundaries from Dids Shape Files |
| `Dids-Activities-Other` | Lease boundaries from Dids Shape Files |
| `Dids-Quarter`, `Dids-Section Surveyed`, `Dids-Section Unsurveyed` | ATS Fabric lines |
| `ERCB Wells - SurfaceHole_AB` | ERCB Well Surface Co-ordinates (no plot) |
| `ERCB Wells - BottomHole_AB` | ERCB Well Bottom Hole Co-ordinates (no plot) |
| `ERCB Wells - Directional_Lines` | ERCB Well Drill Paths |
| `Topo-Buried-Pipe Postgres` | Buried Co-op Pipes |

The Dids descriptions say **"from Dids Shape Files"**, while the drafters now bring DIDS in from Postgres (see [Investigation/README.md](../Investigation/README.md)). The descriptions may just be older than the Postgres workflow; to confirm.
