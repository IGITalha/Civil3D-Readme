# Job Setup (DLL)

A C# add-in for Civil 3D 2026. It's the first piece of a bigger job setup tool. Each piece will also work on its own, and the pieces share information through the drawing properties.

## Status (2026-12-07)

- `JOBINFO` works in Civil 3D 2026 (tested 2026-12-04). **Not deployed to drafters.**
- Moving out of `Civil3D-Readme/DotNet/JobSetup` into **its own repo**. The page 1 notes and decisions stay in `Civil3D-Readme` (README.md, DECISIONS.md §C). When something changes, update both READMEs.
- Next: more clients, a read-only SharePoint login, then the background data piece.

## What it does

Command **`JOBINFO`** fills in two drawing properties:

| Property | Where it comes from |
|---|---|
| `Job No.` | The drawing's folder: `W:\2025\25475\...` gives `25475` |
| `Operator` | The **Firm** in the SharePoint **Project Registry**, turned into the page 1 short name with the list in [ClientNames.cs](ClientNames.cs) (e.g. Tourmaline Oil Corporation → `TOURMALINE`) |

1. Run `JOBINFO` in a job drawing.
2. A small window opens and looks the job up straight away.
3. Check the values and click **Save**.

- **Same property names as the CSF dialog**, so WNH and the title block fields pick them up.
- **The registry is only read.** The tool never writes to SharePoint.
- **Nothing is guessed.** If the job isn't in the registry, or its Firm isn't in the client list, the drafter picks the Operator.
- **Nothing existing is changed.** No existing files, routines or load lines are touched. It only runs when someone types `JOBINFO`.

## Files

| File | What it is |
|---|---|
| [Commands.cs](Commands.cs) | The `JOBINFO` command |
| [JobInfoForm.cs](JobInfoForm.cs) | The window |
| [JobNumber.cs](JobNumber.cs) | Job number from the drawing's folder |
| [ProjectRegistry.cs](ProjectRegistry.cs) | Reads one job from the Project Registry (Microsoft Graph, GET only) |
| [ClientNames.cs](ClientNames.cs) | Firm → Operator list. Add a client here, spelled exactly as the registry's Firm. |
| [DrawingProps.cs](DrawingProps.cs) | Reads and writes the drawing's custom properties |
| [Settings.cs](Settings.cs) | Loads the settings file |

## Project Registry

- Site: `https://integratedgeo.sharepoint.com/sites/IGHub`, list **Project Registry**.
- The job number is matched against **IG Project Code** (`IG_x0020_Project_x0020_Code`, indexed). The client is in **Firm**.
- A lookup takes about half a second.

## Build

Needs the .NET 10 SDK and Civil 3D 2026 installed (Civil 3D 2026 runs on .NET 10). The project references AutoCAD's own DLLs (`acmgd`, `acdbmgd`, `accoremgd`) from `C:\Program Files\Autodesk\AutoCAD 2026` (`AcadDir` in [JobSetup.csproj](JobSetup.csproj)); change it if AutoCAD is installed elsewhere.

```
dotnet build -c Release
```

Output: `bin\Release\net10.0-windows\IGI.JobSetup.dll`. Close Civil 3D before rebuilding: it locks the DLL once loaded.

## Use it in Civil 3D

1. `NETLOAD` → pick `IGI.JobSetup.dll`. If a security warning appears, click **Load once**.
2. Open a job drawing and type `JOBINFO`.

`NETLOAD` lasts for one Civil 3D session.

## Settings (not in git)

Copy [settings.example.json](settings.example.json) to `%APPDATA%\Integrated Geomatics\JobSetup\settings.json` and fill in the SharePoint login. **Never commit the filled-in copy: the repo is public.** Without it, `JOBINFO` still works, but the drafter picks the Operator.

For now it uses the SearchRequestAutomation app login. That login can read **and write** all of SharePoint, so before this goes to drafters, IT should make a read-only login for the Project Registry.

## Still to do

- Add the clients that aren't in the list yet (Jupiter Resources, ConocoPhillips, Megalodon, Bonterra, Parallax, Devon, Modern, Ovintiv…).
- A read-only SharePoint login for drafters.
- Next piece: bringing in background data (DIDS, wells) from the Postgres database.
