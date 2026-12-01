const fs = require('fs');
const path = require('path');
const {
  Document, Packer, Paragraph, TextRun, Table, TableRow, TableCell, WidthType, ImageRun,
  ShadingType, AlignmentType, HeadingLevel, LevelFormat, BorderStyle, Footer, PageNumber,
  TableOfContents, PageBreak,
} = require('docx');

const IMG = path.join(__dirname, 'img');
const W = 10080;            // text width in DXA (US Letter, 0.75 in margins)
const WPX = 672;            // text width in px at 96 dpi
const FONT = 'Arial';

// ---------- helpers ----------
function runs(s, opts = {}) {
  return String(s).split(/(\*\*[^*]+\*\*|`[^`]+`)/).filter(Boolean).map(p => {
    if (p.startsWith('**')) return new TextRun({ ...opts, text: p.slice(2, -2), bold: true });
    if (p.startsWith('`')) return new TextRun({ ...opts, text: p.slice(1, -1), font: 'Consolas' });
    return new TextRun({ ...opts, text: p });
  });
}
const P = (s, o = {}) => new Paragraph({ children: runs(s), spacing: { after: 120 }, ...o });
const H1 = s => new Paragraph({ heading: HeadingLevel.HEADING_1, children: [new TextRun(s)], pageBreakBefore: true });
const H2 = s => new Paragraph({ heading: HeadingLevel.HEADING_2, children: [new TextRun(s)] });
const H3 = s => new Paragraph({ heading: HeadingLevel.HEADING_3, children: [new TextRun(s)] });
const B = (s, lvl = 0) => new Paragraph({ numbering: { reference: 'bul', level: lvl }, children: runs(s), spacing: { after: 60 } });
let numId = 0;
const NL = items => { const ref = 'n' + (numId++); numRefs.push(ref); return items.map(s => new Paragraph({ numbering: { reference: ref, level: 0 }, children: runs(s), spacing: { after: 60 } })); };
const numRefs = [];
const gap = () => new Paragraph({ children: [], spacing: { after: 80 } });
const code = lines => lines.map((s, i) => new Paragraph({
  children: [new TextRun({ text: s || ' ', font: 'Consolas', size: 17 })],
  shading: { fill: 'F2F2F2', type: ShadingType.CLEAR, color: 'auto' },
  spacing: { after: i === lines.length - 1 ? 160 : 0 },
}));
const callout = (s, fill = 'EAF1FB') => new Table({
  width: { size: W, type: WidthType.DXA }, columnWidths: [W],
  rows: [new TableRow({ children: [new TableCell({
    width: { size: W, type: WidthType.DXA },
    borders: { top: { style: BorderStyle.NONE }, bottom: { style: BorderStyle.NONE }, right: { style: BorderStyle.NONE }, left: { style: BorderStyle.SINGLE, size: 24, color: '2563EB' } },
    shading: { fill, type: ShadingType.CLEAR, color: 'auto' },
    margins: { top: 100, bottom: 100, left: 180, right: 140 },
    children: [].concat(s).map(t => new Paragraph({ children: runs(t), spacing: { after: 40 } })),
  })] })],
});

const border = { style: BorderStyle.SINGLE, size: 4, color: 'BFBFBF' };
const borders = { top: border, bottom: border, left: border, right: border };
const STATUS = { 'Works': 'E3F4E8', 'Fix built': 'FFF4D6', 'Open': 'FDE7E7', 'On O:': 'E3F4E8', 'Built': 'FFF4D6', 'To do': 'FDE7E7', 'Asked': 'FFF4D6' };
function table(headers, rows, fr, opt = {}) {
  const total = fr.reduce((a, b) => a + b, 0);
  const widths = fr.map(f => Math.floor(W * f / total));
  widths[widths.length - 1] += W - widths.reduce((a, b) => a + b, 0);
  const cell = (txt, i, head) => {
    let shade;
    if (!head && opt.statusCol === i) { const k = Object.keys(STATUS).find(k => String(txt).startsWith(k)); if (k) shade = STATUS[k]; }
    return new TableCell({
      borders, width: { size: widths[i], type: WidthType.DXA },
      shading: head ? { fill: 'DCE6F2', type: ShadingType.CLEAR, color: 'auto' } : shade ? { fill: shade, type: ShadingType.CLEAR, color: 'auto' } : undefined,
      margins: { top: 50, bottom: 50, left: 90, right: 90 },
      children: String(txt).split('\n').map(line => new Paragraph({ children: runs(line, { size: 17, bold: head || undefined }) })),
    });
  };
  return new Table({
    width: { size: W, type: WidthType.DXA }, columnWidths: widths,
    rows: [new TableRow({ tableHeader: true, children: headers.map((h, i) => cell(h, i, true)) }),
      ...rows.map(r => new TableRow({ cantSplit: true, children: r.map((c, i) => cell(c, i, false)) }))],
  });
}
function pngSize(f) { const b = fs.readFileSync(f); return [b.readUInt32BE(16), b.readUInt32BE(20)]; }
let fig = 0;
function image(name, caption, widthFrac = 1) {
  const f = path.join(IMG, name + '.png'); const [w, h] = pngSize(f);
  const dw = Math.round(WPX * widthFrac), dh = Math.round(dw * h / w);
  fig++;
  return [
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { before: 80, after: 40 }, keepNext: true,
      children: [new ImageRun({ type: 'png', data: fs.readFileSync(f), transformation: { width: dw, height: dh } })] }),
    new Paragraph({ alignment: AlignmentType.CENTER, spacing: { after: 160 },
      children: [new TextRun({ text: `Figure ${fig}. ${caption}`, italics: true, size: 17, color: '595959' })] }),
  ];
}
const TBD = 'To be filled';

// ---------- content ----------
const snippet = `(progn (vl-load-com) (setq i 0 ss (ssget "_X" '((0 . "LWPOLYLINE,LINE") (8 . "Drill Path") (410 . "Model")))) (princ (strcat "\\nDrill Path objects: " (itoa (sslength ss)))) (repeat (sslength ss) (setq e (ssname ss i) i (1+ i) a (vlax-curve-getStartPoint e) b (vlax-curve-getEndPoint e)) (princ (strcat "\\n" (itoa i) ". " (cdr (assoc 0 (entget e))) "  start " (rtos (car a) 2 1) "," (rtos (cadr a) 2 1) "  end " (rtos (car b) 2 1) "," (rtos (cadr b) 2 1) "  length " (rtos (vlax-curve-getDistAtParam e (vlax-curve-getEndParam e)) 2 1)))) (sssetfirst nil ss) (princ))`;

const body = [
  // ======================= COVER =======================
  new Paragraph({ heading: HeadingLevel.TITLE, children: [new TextRun('Wellsite Page 1 Automation')] }),
  new Paragraph({ children: [new TextRun({ text: 'Standards, scenarios, solutions and open questions', size: 28, color: '2E5597' })], spacing: { after: 200 } }),
  P('**Living document.** Started 2026-12-01. Add every new scenario testers find, answer the questions as drafters reply, and keep the changes log current. Sections marked "To be filled" are kept on purpose so nothing is forgotten.'),
  table(['Part of page 1', 'Command', 'Status today'], [
    ['Well name lines (header)', '`WNH`', 'On O: for testing since 2026-12-01'],
    ['Area tables (Area Required, Disposition, Timber)', '`ARTS`', 'Fixes built in the repo copy, not on O:'],
    ['Upland / Wetland table', '`AWUW`', 'Not changed yet'],
    ['Incidental Activities table', '`IAL` / `IAT`', 'Not changed yet'],
    ['Title line, LS line, ELEVATIONS, legend, notes', 'none yet', 'To be filled'],
  ], [4, 2, 4]),
  gap(),
  H3('How to use this document'),
  B('**Testers:** run the command on a copy of a job; if anything is wrong, add a row to the scenarios table for that command (with the job number and screenshots).'),
  B('**Drafters:** answer the questions tables. Tell us when a drafting habit has a reason we haven\'t seen.'),
  B('**Chase / CAD standards:** approve or change the proposed standards (layers, object types).'),
  B('**Whoever changes a routine:** add a line to its changes log, and only copy to O: after the tests in Appendix A pass.'),
  new Paragraph({ children: [new TextRun({ text: 'Contents', bold: true, size: 26, color: '1F3864' })], spacing: { before: 240, after: 80 } }),
  new TableOfContents('Contents', { hyperlink: true, headingStyleRange: '1-2' }),
  P('(If the contents list is empty, right-click it in Word and choose Update Field.)', { spacing: { before: 80 } }),

  // ======================= 1. HOW WE WORK =======================
  H1('1. How we work'),
  P('The goal is the **correct page 1 straight from the commands**, with no guessing. A command can only be reliable if the drawing is drafted to an agreed standard, so each part of page 1 goes through the same steps. We look at it from the drafter\'s side as well as the automation side: some drafting habits exist for a reason.'),
  ...image('d1_process', 'The six steps every command goes through.'),
  H2('1.1 The steps'),
  table(['Step', 'What happens', 'Who'], [
    ['1. Find', 'Run the command on real jobs (copies only). Record anything wrong as a scenario: job, what it did, what it should do, screenshots.', 'Testers'],
    ['2. Ask', 'Find out why the drawing is drafted that way. A habit may have a reason (for example, each drill path leg labelled with its own length and bearing).', 'Drafters'],
    ['3. Standard', 'Agree the layer, object type and drafting rule. Check no other routine depends on that layer in a different way (section 2.10).', 'Chase, CAD support'],
    ['4. Build', 'The command follows the standard, and warns clearly when a drawing doesn\'t follow it instead of guessing.', 'Talha'],
    ['5. Test twice', 'Run on the messy drawing as received, then on the same drawing after a drafter cleans it to the standard. Compare both with the issued plan.', 'Testers, drafters'],
    ['6. Release', 'Copy to O: only when tests pass and the standard is agreed. Log the change.', 'Talha, with approval'],
  ], [1.4, 6.6, 2]),
  gap(),
  H2('1.2 Testing a drawing twice'),
  table(['Run', 'Drawing', 'What it tells us'], [
    ['A', 'As received (messy)', 'How the command copes with real drafting today. Every difference is a scenario.'],
    ['B', 'Same drawing, cleaned to the standard by a drafter', 'Whether the standard is enough. If B is still wrong, the command or the standard needs fixing.'],
  ], [1, 3.5, 5.5]),
  gap(),
  H2('1.3 What to record for a scenario'),
  B('Job number and revision, and which command'),
  B('Screenshot of what the command wrote, and of what it should be (issued plan)'),
  B('The command line text (press F2 and copy), including any warnings or Notes'),
  B('For WNH: the output of the drill path list in Appendix A'),
  B('Whether a cleaned drawing gives the right answer (run B)'),

  // ======================= 2. WNH =======================
  H1('2. Well name header (WNH)'),
  callout(['**In one line:** WNH reads the drill paths and section labels in Model, works out each well\'s name, shows them in a window for you to check and order, then writes them on page 1 and updates the drawing properties.']),
  gap(),
  H2('2.1 What WNH writes'),
  P('One line per well at the top of page 1, under the PLAN SHOWING title:'),
  ...image('s_23022_header', '23022 R9 (Tourmaline): 8 wells, new and existing, in two strike areas (SMOKY and RESTHA). WNH reproduces these lines.', 0.75),
  table(['Part', 'Example', 'Rule'], [
    ['Operator', 'CVE, TOURMALINE', 'Licensee name or its AER-accepted short form, in capitals'],
    ['UWI event', '100, 102, 103', 'First well in an LSD is 100. CVE shows "100"; Tourmaline, Whitecap and Acerta leave it out but show 102 / 103.'],
    ['HZ / DD', 'HZ', 'From the drawing property "HZ or DD"; blank for vertical'],
    ['Strike area / field', 'SMOKY, LELAND', 'AER abbreviation for the bottom hole section. A designated field wins over a strike area (OGCR s.13.020).'],
    ['Location', '15-22-60-26', 'Bottom hole LS-SEC-TWP-RGE'],
    ['Length', '29 characters', 'At most 36 characters including spaces (OGCR s.13.020). Over 36 → the client\'s short form is used, or a warning.'],
  ], [1.6, 2.2, 6.2]),
  gap(),
  H2('2.2 How WNH works'),
  ...image('d2_wnh_flow', 'What WNH reads, what it works out, and what it writes.'),
  table(['Step', 'What happens'], [
    ['1. Check properties', 'If Operator is still the template placeholder (OPERATOR), it asks once. A placeholder Strike Area (STRIKE) is looked up from the first bottom hole; it only asks if the lookup finds nothing. A full strike name (e.g. Berland River West) is changed to its abbreviation (BERLRW). On a fresh drawing (Sur LS = X) it asks HZ / DD / Vertical.'],
    ['2. Find the new wells', 'Every object on Drill Path. The end near the other paths is the well centre; the far end is the bottom hole. With one path, the first vertex is the well centre.'],
    ['3. Legal locations', 'Turns each well centre and bottom hole into LS-SEC-TWP-RGE-MER from the section labels (section 2.4).'],
    ['4. Existing wells', 'Reads AER survey lines that start on the pad (section 2.8). They always count for 100 / 102, but are only listed for Tourmaline.'],
    ['5. UWIs', 'Wells ending in the same LSD get 100, 102, 103, existing wells first (section 2.5).'],
    ['6. Build names', 'Strike area per bottom hole section (section 2.7), then Operator + UWI + HZ/DD + strike area + location. Counts the characters.'],
    ['7. Suggest an order', 'Page 1\'s current order if every well is already there; else new wells in the ELEVATIONS note order, then existing wells.'],
    ['8. Window', 'Names with character counts, a Notes box (warnings, strike data date, surface LS), Move Up / Move Down, Write to page 1 or Cancel.'],
    ['9. Find page 1', 'The current tab if it\'s a page 1, else the only page 1; if there are several (fresh template), it asks which one.'],
    ['10. Write', 'Replaces the name lines in page 1\'s current height and spacing, moves the lines below, fixes WELL / WELLS.'],
    ['11. Update properties', 'Fills the Sur and BH drawing properties and runs UPDATEFIELD so the LS line matches. One U undoes everything.'],
  ], [2, 8]),
  gap(),
  H2('2.3 Where each part of the name comes from'),
  table(['Part', 'Where WNH reads it', 'If it isn\'t there'], [
    ['Wells', 'Every `LWPOLYLINE` or `LINE` on **Drill Path** in Model', '"Bottom Hole 100/5-18" text on **Drill Path Text**, then the BH drawing properties (one well only)'],
    ['LS-SEC-TWP-RGE', 'MTEXT on **10-Section Labels** (section number over Twp-Rge-Mer at each section centre)', 'Twp/Rge from **ATS Labels Quarter**, then the BH properties (marked * in the list)'],
    ['UWI', 'Other wells (new and existing) ending in the same LSD; a "Bottom Hole 102/…" label overrides', '100. Warns if an AER point on **bottom_hole** is already in the LSD'],
    ['Operator', 'Drawing property **Operator**', 'Asks once, saves it'],
    ['HZ / DD', 'Drawing property **HZ or DD**', 'Asks on a fresh drawing'],
    ['Strike area', '`Well Name Header - Strike Areas.txt` (AER data per section)', 'Page 1\'s current names, then the **Strike Area** property'],
    ['Existing wells', '**ERCB Wells - Directional_Lines** and **well_bore** lines starting within 100 m of a new well centre', 'None listed'],
    ['Client style', 'Client table at the top of the .lsp', 'Defaults: no 100, new wells only'],
    ['Line order', 'Page 1\'s current order, the ELEVATIONS note, or wellhead position', 'You set it in the window'],
  ], [1.6, 4.6, 3.8]),
  P('WNH never uses: UDP, the UWI drawing property for drill-path wells (one value can\'t describe a pad), or the company Postgres strike_region table.', { spacing: { before: 80, after: 120 } }),
  H2('2.4 How the legal location is worked out'),
  ...image('d4_lsd', 'LSD numbering inside a section, and the steps WNH follows for each point.'),
  H2('2.5 UWI numbering (100 / 102 / 103)'),
  ...NL([
    'Wells are grouped by the LSD their bottom hole is in.',
    '**Existing** wells are numbered first (they were licensed first), from the south wellhead to the north: 100, then 102, 103…',
    '**New** wells take the next free number in their LSD. A new well ending in an LSD that already has an existing well gets 102, and the Notes say why.',
    'A "Bottom Hole 102/…" label on Drill Path Text overrides the number.',
    'The UWI drawing property is **not** used for drill-path wells: one value would put the same number on every well.',
    'Whether "100" is shown depends on the client (section 2.6).',
  ]),
  H2('2.6 Client styles'),
  table(['Client', 'Show 100', 'List existing wells', 'Short form', 'Checked against AER ST37 well list'], [
    ['CVE (Cenovus)', 'Yes', 'No', '—', 'About half of 345 HZ wells show 100; IGI sheet and manager say always show it'],
    ['TOURMALINE', 'No', '**Yes (only client)**', '—', 'Never shows 100 (0 of 609); 102 / 103 shown'],
    ['WHITECAP', 'No', 'No', 'WCP', 'Never shows 100 (0 of 471); AER has accepted WCP'],
    ['ACERTA', 'No', 'No', 'AOC', 'AOC on 2020–2024 licences, ACERTA on 2026'],
    ['Any other client', 'No', 'No', '—', 'Works with these defaults; the Notes say so. Add one line to the table to change it.'],
  ], [1.7, 1, 1.5, 1.2, 4.6]),
  P('Confirmed by the manager (November 2026): Cenovus is always CVE and always shows 100; only Tourmaline lists existing wells on page 1. Existing wells still count for 102 / 103 for every client.', { spacing: { before: 80, after: 120 } }),
  H2('2.7 Strike areas'),
  P('The AER\'s field / strike area for every section in Alberta is kept in `Well Name Header - Strike Areas.txt` (about 200 KB, one line per township). Example lines:'),
  ...code(['60-3-6|1-17=RESTHA|18=SMOKY|19-29=RESTHA|30-31=SMOKY|32-36=RESTHA', '60-4-6|1-31=SMOKY|32-33=KAKWA|34-36=SMOKY', '59-24-5|...|13=BERLR+PLACID|...     <- "+" = section split between two areas']),
  table(['Question', 'Answer'], [
    ['Which area does a well get?', '1) The AER data for its bottom hole section (field wins over strike area). 2) Page 1, if it already shows more than one area. 3) The Strike Area drawing property.'],
    ['Section split between two areas?', 'About 1,900 sections. If page 1 already shows one of the two, WNH keeps it. Otherwise it **asks** (numbered list, once per section): "Which strike area for the bottom hole(s) in Sec 31-60-3? [1-2] <1>".'],
    ['Pad on a boundary, sections whole?', 'No question: each well simply gets its own section\'s area (23022: SMOKY and RESTHA).'],
    ['Where is the file found?', '1) WNH_STRIKE_FILE setting. 2) AutoCAD support path or drawing folder. 3) The folder of the .lsp. 4) O:\\IGI\\Cad Support\\Visual LISP Development\\. 5) Not found → asks once with a file picker and remembers it (Windows registry, per user).'],
    ['How old is the data?', 'The Notes box shows the date. Refresh monthly from the AER Order System download (section 2.17).'],
  ], [2.6, 7.4]),
  gap(),
  H2('2.8 Existing wells'),
  table(['Situation in the drawing', 'What WNH does'], [
    ['Exact copies of the same AER line (start and end within 1 m)', 'Keeps one'],
    ['An AER line that is really one of the new wells (start within 10 m and end within 100 m of a Drill Path)', 'Skips it'],
    ['Twin wells starting about 5 m apart (4-25 and 102/4-25)', 'Keeps both'],
    ['Hand-drawn path (2–3 vertices) and an AER survey leaving the same spot within 15°', 'One well; uses the drawn end (licensed bottom hole) and warns if the survey ends in another LSD'],
    ['Vertical existing well (no directional line)', '**Not picked up.** Add by hand.'],
    ['Listed on page 1?', 'Only for Tourmaline, under the new wells, colour **ByLayer (black)**. New wells keep the template colour 160 (blue).'],
  ], [5, 5]),
  gap(),
  H2('2.9 Page 1: how WNH finds it and what it changes'),
  B('Finds a TEXT starting with **PLAN SHOWING** inside a layout\'s paper area (template examples parked off the sheet are ignored). Current tab first.'),
  B('Name lines = TEXT centred under the title in the same style (IGI Ex Bold), each within about one line gap of the one above. A line only counts if it ends in a location or X-XX-XX-XX (keeps WNH off the Participant Involvement Map).'),
  B('Lines below (WELL(S) DRILLED, LS line, county) within 3.5 line gaps are moved to suit.'),
  B('New lines copy the old top line: layer Titleblock, style IGI Ex Bold, height 5, middle-centred, 7.919 apart. The template placeholder field is removed.'),
  B('Header fitting (shrink to fit, minimum 60%) is built but **switched off** (WNH_FIT nil).'),
  table(['Drawing property', 'Read / written', 'Use'], [
    ['Operator', 'Read (asked if placeholder)', 'First part of the name'],
    ['HZ or DD', 'Read (asked on a fresh drawing)', 'HZ, DD or blank'],
    ['Strike Area', 'Read; set to the first well\'s area after writing', 'Fallback strike area'],
    ['UWI', 'Read only when there are no drill paths', 'Ignored for drill-path wells'],
    ['Sur LS / Sec / Twp / Rge, Mer', '**Written**', 'Surface location (first well) → LS line fields'],
    ['BH LS / Sec / Twp / Rge', '**Written** (read as a fallback)', 'Bottom hole of the first well'],
  ], [3, 3, 4]),
  gap(),
  H2('2.10 Layers WNH reads, and who else uses them'),
  P('Text search of 94 .lsp files on O: and the add-ins in C:\\Integrated CAD (2026-12-01). Needed before any layer standard changes.'),
  table(['Layer', 'Object', 'WNH uses it for', 'Other routines found using it'], [
    ['Drill Path', 'LWPOLYLINE, LINE', 'New wells', 'None found'],
    ['Drill Path Text', 'TEXT / MTEXT', 'Bottom Hole labels (UWI override, fallback)', 'None found'],
    ['10-Section Labels', 'MTEXT', 'Legal location', 'Integrated Geomatics library, D56VP, FNCVP, Section Selection, TWP Layer Cleanup, the .NET add-in'],
    ['ATS Labels Quarter', 'MTEXT', 'Twp/Rge fallback', 'UDP, WellData, Wellsite Notes, Crossing Box, Pipeline Right-of-Way, Nearest Urban Centre, Freehold Area Text, the .NET add-in'],
    ['ERCB Wells - Directional_Lines', 'LWPOLYLINE', 'Existing wells', 'None found (AER data)'],
    ['well_bore', 'LWPOLYLINE', 'Existing wells', 'None found (AER data)'],
    ['bottom_hole', 'POINT', 'UWI warning', 'None found (AER data)'],
    ['Topo-WC-Symbols', 'Blocks (Wellhead, plwellhead)', 'Not read', '`DLO` (Draw Local Offsets), Section Selection'],
    ['MSCalc', 'LINE, LWPOLYLINE', 'Not read', 'Section Selection (surveyed boundary)'],
  ], [2.4, 1.7, 2.3, 3.6]),
  P('Caveat: a text search can miss names built in code or stored differently in compiled files. Confirm with Don Grout / CAD support before changing a shared layer.', { spacing: { before: 80, after: 120 } }),
  H2('2.11 Warnings WNH shows'),
  table(['Warning', 'Meaning / what to do'], [
    ['<-- OVER 36!', 'Name too long. Use the AER short form for the operator or strike area.'],
    ['bottom hole is only N m from an LSD line', 'The LS could be either side, or a road allowance. Check it.'],
    ['label on the drawing says …', 'A Bottom Hole label disagrees with the calculated LS-SEC. One is wrong.'],
    ['an AER bottom hole is already in this LSD - UWI may need to be 102', 'Another pad\'s well ends in the same LSD. Check the licence.'],
    ['UWI 102 - an existing well on this pad also ends in …', 'Information: why it isn\'t 100.'],
    ['AER survey line ends in X, the drawn path in Y', 'Licensed bottom hole and survey disagree.'],
    ['Strike Area "…" is not in the AER list', 'Typo, or a name the AER doesn\'t use.'],
    ['Sec … is split between …', 'Section in two strike areas; check the strike area map.'],
    ['Well centres are in more than one LS', 'The surface line may need fixing by hand.'],
    ['* after a name', 'Twp/Rge came from the BH properties, not the drawing.'],
  ], [4.2, 5.8]),
  gap(),

  H2('2.12 How drill paths are really drawn'),
  P('Four real jobs show three different ways of drawing a drill path. WNH on O: treats **every object** on Drill Path as one well, so only the first way gives the right names today.'),
  ...image('d3_paths', 'The three ways found so far, and how many names WNH makes per well.'),
  H3('26182 R3 (CVE, 4 wells): polyline + lines on top'),
  P('12 objects on Drill Path: 4 polylines (well centre → landing → bottom hole) and 8 lines on top of them (well centre → landing, landing → bottom hole). The lines ending at the landing points became extra names in sections 28 and 33.'),
  ...image('s_26182_paths', '26182: the 4 drill paths from the pad in section 33 to section 22 (all 12 objects highlighted).', 0.55),
  ...image('s_26182_expected', '26182: what page 1 should say (4 wells).', 0.8),
  ...image('s_26182_wnh', '26182: what WNH on O: wrote (12 lines).', 0.8),
  H3('26099 (Tourmaline, 4 wells): separate lines, each leg labelled'),
  P('9 lines on Drill Path, 2–3 per well, joined end to end. Each leg carries its own label (for example "Drill Path 2026.73 270°59\'20""). A copy of one leg sits on MSCalc, on top of the Drill Path line.'),
  ...image('s_26099_drillpath', '26099: a Drill Path line (well centre to start of horizontal) with leg labels.', 0.8),
  ...image('s_26099_mscalc', '26099: the MSCalc copy on top of the horizontal leg (Selection box shows two lines).', 0.8),
  ...image('s_26099_page1', '26099: page 1 should say 4 HZ wells.', 0.8),

  H2('2.13 Scenarios found, and what could be done'),
  P('"Today" = the version on O: from 2026-12-01. Add a row for every new case.'),
  table(['#', 'Scenario', 'Job', 'Today', 'What could be done', 'Status'], [
    ['1', 'Each path is one polyline, well centre to bottom hole', '26345, 23022', 'Correct', 'Nothing. This is the proposed standard.', 'Works'],
    ['2', 'Polyline + lines drawn on top of it', '26182', '12 names for 4 wells', 'A) WNH skips pieces lying on a longer path (built). B) Standard: nothing extra on Drill Path. C) Warn when an object lies on another.', 'Fix built, parked'],
    ['3', 'Separate lines end to end, each leg labelled', '26099', '9 names for 4 wells', 'A) WNH joins touching pieces (built). B) Draw one polyline and label legs from it, if drafters agree (Q1).', 'Fix built, parked'],
    ['4', 'Copy of a leg on MSCalc on top of the Drill Path line', '26099', 'Ignored (correct)', 'Find out what the copy is for (Q2). No change needed in WNH.', 'Works'],
    ['5', 'Pieces not snapped (small gap)', 'none yet', 'Extra names', 'A) Loosen the join tolerance (0.01 m now). B) Warn about near-touching pieces. C) Standard: snap.', 'Open'],
    ['6', 'Pad on a strike boundary, sections whole', '23022', 'Correct, no question', 'Nothing', 'Works'],
    ['7', 'Bottom hole in a section split between two areas', 'none yet', 'Asks which one', 'Nothing; confirm on a real job', 'On O:'],
    ['8', 'Strike area file not found', 'tester PC', 'Asks once, remembers', 'Nothing', 'On O:'],
    ['9', 'Existing wells listed (Tourmaline)', '23022', 'Listed, black (ByLayer)', 'Confirm colour and order standard (Q4)', 'Works'],
    ['10', 'Drill path from another pad / section ends in or near our pad', 'none yet', 'Listed as our well', 'A) Own layer for other pads\' paths. B) WNH ignores paths that don\'t start at our well centres. C) Show it on the plan but not in the header (Q3).', 'Open'],
    ['11', 'Old design paths left on Drill Path', 'none yet', 'Listed', 'A) Standard: delete or move. B) WNH warns about paths far from the pad.', 'Open'],
    ['12', 'Vertical well (no drill path)', 'none yet', 'Missed, no warning', 'A) Ask when a well centre symbol has no path. B) Warn. Needs a real job first (Q5, Q6).', 'Open'],
    ['13', 'Well centre symbols: Wellhead / plwellhead on Topo-WC-Symbols at path starts', '26099, 23022', 'Not read', 'Could be used to count wells and spot missing paths, once confirmed (Q6)', 'Open'],
    ['14', 'Path drawn backwards (bottom hole → well centre)', 'any', 'Correct (uses the end nearest the other paths)', 'Nothing; single-path pads take the first vertex as the well centre', 'Works'],
    ['15', 'Tourmaline name shows 100 (TOURMALINE 100 HZ SMOKY …) although 23022 and the AER list leave 100 out', '26099', 'Writes TOURMALINE HZ … (no 100)', 'Confirm which is right (Q8); if both happen, find what decides it (licence date? well type?)', 'Open'],
  ], [0.35, 2.4, 1, 1.4, 3.6, 1.25], { statusCol: 5 }),
  gap(),
  H2('2.14 Proposed standard (draft, for discussion)'),
  table(['Rule', 'Why', 'What WNH does if the rule is broken', 'Still to confirm'], [
    ['One **polyline** per well on Drill Path, well centre → bottom hole, snapped', 'One object = one well; nothing to guess', 'Skips copies, joins pieces (parked fix); warns otherwise', 'Q1'],
    ['Nothing else on Drill Path (no construction lines, copies, old designs)', 'Every object becomes a name', 'Lists it (today)', 'Q2'],
    ['Existing wells on their own layer, never on Drill Path', 'Keeps new and existing apart; existing still count for 102', 'Reads AER layers already', 'Q3, Q4'],
    ['Other pads\' paths on their own layer', 'Must not become our names but may need showing', 'Lists them (today)', 'Q3'],
    ['Well centre symbol for every new well on Topo-WC-Symbols', 'Lets WNH spot a well with no path', 'Not read yet', 'Q5, Q6'],
    ['10-Section Labels kept in the drawing', 'WNH needs them for the LSD', 'Falls back to properties, marked *', '—'],
  ], [3, 2.5, 2.5, 2]),
  gap(),
  H2('2.15 Questions for drafters'),
  table(['#', 'Question', 'Asked to', 'Answer'], [
    ['Q1', 'Why are some drill paths drawn as separate lines (26099) or as lines on top of a polyline (26182)? Is it to label each leg with length and bearing? Could one polyline do the same job?', '', ''],
    ['Q2', 'What is the MSCalc copy of a drill path leg for (26099)? MSCalc is also used by Section Selection.', '', ''],
    ['Q3', 'A drill path from another pad or section ends in or near our pad: should it show on the plan? On page 1? Which layer?', '', ''],
    ['Q4', 'Tourmaline only: is black (ByLayer) under the new wells the standard for existing wells? In which order? Which layer should existing well paths go on?', '', ''],
    ['Q5', 'How is a vertical well drawn, and how is it named on page 1 (no HZ / DD)? Need a real job.', '', ''],
    ['Q6', 'Are the Wellhead / plwellhead blocks on Topo-WC-Symbols always proposed well centres, or also existing wellheads?', '', ''],
    ['Q7', 'Are drill path pieces always snapped end to end?', '', ''],
    ['Q8', '26099 page 1 shows TOURMALINE 100 HZ SMOKY, but 23022 and the AER well list leave 100 out for Tourmaline. Which is right, and what decides it?', '', ''],
  ], [0.5, 6.2, 1.5, 1.8]),
  gap(),
  H2('2.16 Settings (top of the .lsp)'),
  table(['Setting', 'Default', 'Meaning'], [
    ['WNH_MAX_LENGTH', '36', 'AER limit, characters and spaces'],
    ['WNH_FIT', 'nil', 'T = shrink names to fit page 1; nil = keep current height and spacing'],
    ['WNH_NAME_HEIGHT / WNH_DEFAULT_SPACING', '5.0 / 7.919', 'Standard name height and line gap (used when fitting)'],
    ['WNH_MIN_SCALE / WNH_FIT_MARGIN / WNH_SIDE_MARGIN', '0.6 / 2.0 / 12.0', 'Fitting limits'],
    ['WNH_PATH_LAYER', 'Drill Path', 'New well paths'],
    ['WNH_SECTION_LAYER', '10-Section Labels', 'Section labels'],
    ['WNH_BH_LAYER', 'Drill Path Text', 'Bottom Hole labels'],
    ['WNH_ATS_LAYER', 'ATS Labels Quarter', 'Fallback Twp/Rge'],
    ['WNH_EDGE_WARN', '25.0', 'Metres from an LSD line before warning'],
    ['WNH_EXISTING_LAYERS', 'ERCB Wells - Directional_Lines, well_bore', 'Existing well sources'],
    ['WNH_PAD_RADIUS', '100.0', 'How close (m) an existing line must start to a new well centre'],
    ['WNH_STRIKE_FILE', 'nil', 'Full path to the strike file if it isn\'t found automatically'],
    ['WNH_CLIENTS', 'see 2.6', 'Client styles'],
  ], [3.8, 2.6, 3.6]),
  gap(),
  H2('2.17 Files, deployment and upkeep'),
  table(['Item', 'Where / how'], [
    ['Routine', 'O:\\IGI\\Cad Support\\Visual LISP Development\\Well Name Header.lsp'],
    ['Strike area data', 'Same folder: Well Name Header - Strike Areas.txt'],
    ['Loaded by', 'One line in O:\\IGI\\Cad Support\\AutoCAD 2026\\acaddoc.lsp and in AutoCAD 2027\\acaddoc.lsp: (load "O:/IGI/Cad Support/Visual LISP Development/Well Name Header.lsp")'],
    ['Refresh open drawings', 'Close and reopen, or paste the load line on the command line'],
    ['Roll back', 'Put ; in front of the acaddoc line and restart Civil 3D. In a drawing, U straight after WNH.'],
    ['Strike data refresh (monthly)', 'Download AER_Order_System_SHP.zip from aer.ca, run tools/build_strike_tracts.py, replace the .txt on O:'],
    ['Strike names (yearly)', 'AER Map-94 list inside the .lsp'],
    ['New client', 'One line in WNH_CLIENTS'],
    ['Code changes', 'Git branch feature/well-name-header; test on 26345, 23022, 26182, 26099 before copying to O:'],
  ], [2.6, 7.4]),
  gap(),
  H2('2.18 Known limits'),
  B('Vertical wells (new or existing) are not found.'),
  B('Road allowance bottom holes (S / W UWI codes) aren\'t detected; there is a warning within 25 m of an LSD line.'),
  B('"Next to a field" rules aren\'t checked; the area is the one the bottom hole section is in.'),
  B('Header fitting is off; if many wells push the header into a table, move the table.'),
  B('Existing-well order on a brand-new page 1 is a guess (south to north); fix it in the window.'),
  H2('2.19 Changes log'),
  table(['Date', 'Change', 'Where'], [
    ['2026-11-25 to 26', 'WNH built: drill paths, section labels, UWIs, strike lookup, client table, existing wells, window', 'Repo'],
    ['2026-12-01', 'Split strike section: asks which area, once per section', 'On O:'],
    ['2026-12-01', 'Strike file not found: asks once, remembered per Windows user', 'On O:'],
    ['2026-12-01', 'Deployed: both files in Visual LISP Development, load line in 2026 and 2027 acaddoc.lsp', 'On O:'],
    ['2026-12-01', 'Drill paths: skip pieces on top of a longer path; join pieces drawn end to end (scenarios 2, 3)', 'Built, parked on git branch wnh-drill-path-fix'],
  ], [1.6, 6, 2.4], { statusCol: 2 }),

  // ======================= 3. AREA TABLES =======================
  H1('3. Area tables'),
  H2('3.1 Why we are doing this'),
  callout([
    '**All the area tables on page 1 describe the same pieces of land.** The pad, the access road and each workspace are measured once, from the polylines in Model, and every table looks at those same areas from a different angle (applied for, inside an existing disposition, already cleared, upland or wetland, temporary workspace).',
    '**So the tables must agree.** If the Area Required polylines are right, every other table can be calculated from them and checked against them. One source means every table is consistent automatically.',
    '**Today they often don\'t come from one source:** values are typed by hand, rows are renamed, tables are exploded, acres are adjusted to force totals to match, and nothing re-checks them when a polyline changes.',
  ]),
  gap(),
  ...image('d5_tables', 'One set of polylines feeds every area table; the green lines are the rules that must hold.'),
  table(['Goal', 'How'], [
    ['One source', 'Every table is calculated from the same closed polylines, on standard layers'],
    ['Consistent tables', 'The rules in 3.6 hold automatically; a checker (ATC) confirms them'],
    ['No hand work', 'Width, length, stockpiles, extensions and existing dispositions come from the drawing, not typing'],
    ['Repeatable', 'Running the command again on the same drawing gives the same tables'],
  ], [2, 8]),
  gap(),
  H2('3.2 The area tables'),
  table(['#', 'Table', 'Columns', 'Made by', 'On which plans'], [
    ['1', 'AREA REQUIRED', 'Hectares · Acres · Length', '`ARTS` (Freehold: `FAT` text / ARTS)', 'All wellsite plans'],
    ['2', 'DISPOSITION AREAS (APPROXIMATE)', 'Outside Existing · Within Existing (ha, ac)', '`ARTS` (same run)', 'Crown'],
    ['3', 'TIMBER SALVAGE (APPROXIMATE)', 'New Cut · Existing Cut (ha, ac); Tourmaline pipeline variant: ha only + Total', '`ARTS` (same run)', 'Crown'],
    ['4', 'AREA WITHIN UPLAND / WETLAND', 'Upland · Wetland · Total (ha, ac)', '`AWUW`', 'Crown (all Crown plans)'],
    ['5', 'INCIDENTAL ACTIVITIES', 'ID · Activity · Lat · Long · Hectares', '`IAL` labels, `IAT` builds', 'When there are workspaces'],
  ], [0.4, 2.6, 3, 2, 2]),
  P('Crown Single / Multi Well and Crown-Hybrid templates have all five; Freehold has only Area Required. Not area tables but next to them: the well coordinate table, ROAD USE (access map page), ACTIVITY / CLIENT (page 2).', { spacing: { before: 80, after: 120 } }),
  table(['Table', 'Answers', 'Rows'], [
    ['Area Required', 'How much land the disposition needs, by component, and how long the road / right-of-way is', 'Site, each Access Road width, Right-of-Way, Road Allowance (length only), Total'],
    ['Disposition Areas', 'How much is on new land vs inside an existing disposition', 'Site, Access Road, TWS, Campsite, Borrow Pit…, Total'],
    ['Timber Salvage', 'How much needs new tree cutting vs ground already cut', 'As above'],
    ['Upland / Wetland', 'How much of the proposed area is wetland vs upland', 'Upland, Wetland, Total'],
    ['Incidental Activities', 'Each workspace outside the main disposition; * = entirely within a disposition', 'IA1, IA2…'],
  ], [2, 5, 3]),
  gap(),
  H2('3.3 How the values are calculated'),
  ...code(['ground hectares = polyline area (m², grid) / 10 000 / CSF²', 'acres           = hectares × 2.4710538146717', 'hectares shown  = rounded to 0.001      acres shown = rounded to 0.01', 'length          = centreline length / CSF, rounded UP to the next metre']),
  B('CSF (combined scale factor) comes from USERR1 (set by CSFSHOW); routines warn if it differs from the drawing property CSF. Examples: 23022 0.999502, 26345 0.999436, 26133 0.999606.'),
  B('`DAREA` (fills <Pad Area> placeholders) does **not** divide by CSF², so it gives grid area (23022: 3.804 instead of 3.808 ha).'),
  B('Values are typed into the tables as plain text, not fields. They don\'t update when shapes change. In 4 of 5 jobs checked, tables had been exploded into loose text.'),
  B('Chase\'s rule: hectares 3 decimals, acres 2 decimals, lengths whole metres rounded up.'),
  H2('3.4 Which layers feed which table'),
  table(['Layer (closed polylines, Model)', 'Area Req.', 'Disposition', 'Timber', 'Upland/Wetland', 'Incidental'], [
    ['Prop-WS', 'Site row', '✓', '✓', '✓', ''],
    ['Prop-AR', 'Access Road row(s): width from text inside, length from centreline', '✓', '✓', '✓', ''],
    ['Prop-RW, Prop-Riser', 'Right-of-Way / Riser Site', '✓', '✓', '✓', ''],
    ['Workspace, Workspace Log Deck / Borrow Pit / Bank Stabilization / Temp Industrial Access', '—', '✓', '✓', '', '✓'],
    ['Areas Linework-Existing Disposition', '', 'Within Existing', '', '', '* on label'],
    ['Areas Linework-Existing Cut', '', '', 'Existing Cut', '', ''],
    ['Areas Linework-Road Allowance', 'Road Allowance (length)', '', '', '', ''],
    ['Areas Linework-Text and Centreline', 'Width text, centreline (length)', '', '', '', ''],
    ['Areas Linework-Wetland', '', '', '', 'Wetland; Upland = total − Wetland', ''],
  ], [3.4, 2.2, 1.2, 1.1, 1.3, 0.8]),
  P('Outside Existing = component − Existing Disposition inside it. New Cut = component − Existing Cut inside it. "Inside" today means the shape lies **wholly** within the component (+0.5 m); a shape crossing the edge is ignored.', { spacing: { before: 80, after: 120 } }),
  H2('3.5 "Existing" means three different things'),
  ...image('d6_existing', 'The same 4.153 ha pad split three ways on the sample extension plan.'),
  table(['Table', '"Existing" means', 'Sample pad'], [
    ['Area Required: Pad Site (Existing)', 'The client\'s old lease being reused / amended', '1.436'],
    ['Disposition: Within Existing', 'Inside any existing disposition (old lease, pipeline ROW, road, someone else\'s lease)', '1.617'],
    ['Timber: Existing Cut', 'Ground physically already cleared, whatever the paperwork', '1.672'],
  ], [3, 5, 2]),
  gap(),
  H2('3.6 Consistency rules'),
  table(['#', 'Rule', 'Formula'], [
    ['F1', 'Every column total = sum of its rows', 'Σ rows = Total (ha and length)'],
    ['F2', 'Site is the same size in every table', 'Σ AR pad rows = Disp Outside + Within = Timber New + Existing'],
    ['F3', 'Access road is the same size in every table', 'Σ AR road rows (all widths) = Disp Out + Within = Timber New + Existing'],
    ['F4', 'Each incidental activity type is the same size in every table', 'Σ IA ha of that type = Disp Out + Within = Timber New + Existing'],
    ['F5', 'Grand total', 'Disp (Out + Within) = Timber (New + Existing) = AR total + IA total'],
    ['F6', 'Extension', 'AR Pad (Existing) ≤ Disp Pad Within Existing'],
    ['F7', 'Acres', 'each acre = its ha × 2.4710538, rounded to 0.01 (allow ±0.01)'],
    ['F8', 'Upland / Wetland', 'Upland + Wetland = Total = AR total (no incidental activities)'],
  ], [0.6, 3.6, 5.8]),
  P('Proved on three issued plans (Plan A pad 2.890, the sample extension, Plan C pad 3.959): **every hectare rule passes**. Problems are only in acres and in values that went stale.', { spacing: { before: 80, after: 120 } }),
  H2('3.7 The acres problem'),
  B('Issued plans take **total acres = sum of row acres** (Plan A Timber New 7.01 + 1.36 + 1.95 = 10.32; converting 4.179 ha would give 10.33).'),
  B('ARTS converts the **total hectares** instead, so it prints a different total than the issued tables. AWUW converts **rounded** hectares and adds the rows. The two routines disagree.'),
  B('Rows are rounded, so acre totals can differ by 0.01 between tables (Plan C: 12.63 vs 12.64). That is rounding, not an error.'),
  B('Some acres were adjusted by hand to force totals to match (Plan A Timber Existing 0.63; Plan C Upland 9.10). The sample\'s Disposition Pad Outside 6.26 ac is impossible for 2.536 ha (always 6.27).'),
  B('**Decision needed (Chase):** one acre rule for every routine.'),
  H2('3.8 Layer findings in real drawings'),
  P('From 8 copied drawings (23022 R9, 23033 R2, 26099, 26133 R2, 26164, 26182 R3, 26335, 26345). Nothing on W: was opened.'),
  table(['Finding', 'Detail', 'Effect'], [
    ['Width / centreline layer always empty', 'Areas Linework-Text and Centreline exists in all 8 drawings with 0 objects. Real width labels are on 10-Text-Legal, 10-Text-Not Legal, Topo-Text ("10.00 Tourmaline A/R").', 'Row named plain "Access Road", length ??? unless the drafter adds temporary text and centrelines, then deletes them'],
    ['No stockpile layer', 'Stockpiles are drawn on Workspace; Workspace-Label text varies (TWS, IA1, 5x228, 30x60)', 'Rows come out as TWS and are renamed by hand'],
    ['Dids layers hold existing dispositions', 'Dids-Activities-Leases / RW / Other reproduce 26182\'s hand values (lease 1.437 vs 1.436; pad within 1.616 vs 1.617; stockpile 0.022)', 'Within Existing could be calculated instead of typed. Road within 0.786 vs 0.759 not explained.'],
    ['Existing layers unreliable', 'Not drawn, numbers typed (23022, 26133, 26182); exact copies of the component (26345); correct (23033 except A2, 26099 pad, 26164, 26335)', 'ARTS would print wrong numbers or none'],
    ['Plans inside an existing disposition', '26099: footprint / licensing, the whole site Within Existing, but the disposition isn\'t drawn or in Dids', 'Must be typed today'],
    ['Old design copies', '26164: 3 pad outlines, 2 sets of workspaces, about 1 km and 40 km apart', 'Double counting if both are selected'],
  ], [2.2, 4.8, 3]),
  gap(),
  ...image('s_26182_page1', '26182 R3 page 1: Pad Site (Existing) / (New) split, two road widths, and the note about disposition numbers in the title.', 0.9),
  H2('3.9 Known issues'),
  table(['#', 'Issue', 'Status'], [
    ['A1', 'Esc or an error leaves almost all layers off', 'Built: fixed in our copy, tested in Civil 3D'],
    ['A2', 'Existing shapes crossing the component edge are ignored (23033: road Existing Cut misses 0.066 ha); 0.5 m tolerance over-counts slightly', 'Built: warning only; real fix = true overlap'],
    ['A3', 'CSF warning repeats dozens of times', 'To do'],
    ['A4', 'Arc polylines traced roughly; corners cut', 'To do'],
    ['A5', 'Road width = first text found inside the road', 'Built: warns on two widths'],
    ['A6', 'Riser-only jobs treated as pipeline', 'To do'],
    ['A7', 'Tourmaline pipeline timber table: no Total label', 'To do'],
    ['A8', 'No check that the tables agree', 'To do (ATC checker)'],
    ['A9', 'Asks site type every run; "Timer" typo', 'Built: typo fixed'],
    ['A10', 'CMDECHO / TILEMODE not restored', 'To do'],
    ['A11', 'No extension support (Pad Site Existing / New split by hand)', 'Built: asks to split from the Dids lease'],
    ['A12', 'Road width / length depend on an always-empty layer', 'Built: asks for width, blank length + warning'],
    ['A13', 'No stockpile layer', 'Built: ARTS side; layer needs approval'],
    ['A14', 'Doesn\'t use the Dids layers', 'To do (true overlap)'],
    ['B1', 'ARTS and AWUW round acres differently', 'To do (needs Chase)'],
    ['B2', 'DAREA doesn\'t apply CSF', 'To do'],
    ['B3', 'No routine checks across tables', 'To do (ATC)'],
    ['C1–C9', 'Values never update; tables exploded / typed over; acres adjusted by hand; per-width rows from temporary polylines; existing linework not drawn; old design copies; components on the wrong layer; existing layers holding copies; plans inside an existing disposition', 'Process / standard'],
  ], [0.8, 6.4, 2.8], { statusCol: 2 }),
  gap(),
  H2('3.10 Built in our copy of ARTS (not on O:)'),
  table(['Fix', 'How it works now'], [
    ['Layers restored (A1)', '*error* handler always turns the layers back on'],
    ['Road width (S1)', 'Reads width text only from Areas Linework-Text and Centreline, strips MTEXT codes, accepts real widths (15.00, 15, 15m, Variable Width). If none, highlights the road and asks, suggesting the nearest A/R label within 30 m.'],
    ['Road length (S2)', 'No centreline → length blank (shown as "-") plus a warning with the area ÷ width estimate; warns if the centreline is more than 15% (and 5 m) off'],
    ['Stockpile (S3)', 'Workspace Stockpile layer → "Stockpile" row in every table (layer to be added to the template)'],
    ['Extension split (S4)', 'A Dids-Activities-Leases polyline wholly inside Prop-WS → asks once to split Pad Site (Existing) / (New); Existing = lease area, New = pad − Existing'],
    ['Warnings (S7)', 'One alert at the end: identical polylines, more than one Prop-WS, an existing shape that copies a component, an existing shape crossing a component edge'],
  ], [2.4, 7.6]),
  P('Tested: unit tests in the AutoCAD console; 26182 in Civil 3D by Talha (split 1.437 / 2.716 worked, warnings shown).', { spacing: { before: 80, after: 120 } }),
  H2('3.11 What could be done'),
  table(['#', 'Solution', 'Solves', 'Effort', 'Status'], [
    ['S1', 'Width: read or ask', 'Missing 10 / 15 widths', 'Small', 'Built'],
    ['S2', 'Length: blank + warning, or pick a centreline', 'Missing lengths', 'Small', 'Built'],
    ['S3', 'Workspace Stockpile layer', 'Stockpiles shown as TWS', 'Small (needs approval)', 'Built'],
    ['S4', 'Extension mode from the Dids lease', 'Hand split', 'Medium', 'Built'],
    ['S5', '**True overlap** with AutoCAD regions instead of "wholly inside"; Within Existing from the Dids layers', 'A2, A14, hand typing', 'Medium', 'To do (next)'],
    ['S6', '"Whole site within existing" switch for footprint / licensing plans', '26099 case', 'Small', 'To do'],
    ['S7', 'Warnings for copies, duplicates, missing width / length', 'Silent wrong numbers', 'Small', 'Built'],
    ['ATC', 'Checker: reads the tables, runs F1–F8, compares with the polylines', 'Inconsistent tables', 'Medium', 'To do'],
    ['Acres', 'One acre rule in ARTS and AWUW', 'B1, C3', 'Small', 'To do (needs Chase)'],
  ], [0.6, 4.2, 2.4, 1.5, 1.3], { statusCol: 4 }),
  gap(),
  H2('3.12 Questions for Chase'),
  table(['#', 'Question', 'Answer'], [
    ['1', 'Total acres: add the row acres, or convert the total hectares?', ''],
    ['2', 'Can we add a Workspace Stockpile layer to the template?', ''],
    ['3', 'Can Within Existing be filled from the Dids layers by default, with the drafter checking it?', ''],
    ['4', 'For extensions, is the existing pad always the Dids-Activities-Leases polyline inside the new pad?', ''],
    ['5', 'For footprint / licensing plans (26099), is the whole site always Within Existing?', ''],
    ['6', '23022: is the extension correctly "within existing"?', ''],
    ['7', 'When can the ARTS fixes go to O:?', ''],
  ], [0.5, 7, 2.5]),
  gap(),
  H2('3.13 Scenarios found (area tables)'),
  table(['Job', 'What we found', 'Status'], [
    ['26182 R3', 'Extension: Pad Site (Existing) 1.436 / (New) 2.717 typed by hand; stockpiles on Workspace; Within Existing typed (Dids layers match to ±0.001)', 'Built (split, stockpile)'],
    ['23033 R2', 'Road Existing Cut shape crosses the road edge → 0.066 ha missed (A2)', 'Built (warning)'],
    ['26345', 'Existing Disposition is a copy of the road; Existing Cut a copy of the pad', 'Built (warning)'],
    ['26099', 'Footprint / licensing: whole site Within Existing, disposition not drawn', 'Open (S6)'],
    ['26164', 'Old design copies 1 km and 40 km away', 'Built (more than one Prop-WS warning)'],
    ['23022 R9', 'Extension 0.609 counted within existing; Prop-WS 3.808 vs 3.809', 'Open (Q6)'],
    ['26133 R2', 'Stale values: TWS 0.360 vs 0.361 measured', 'Open (process)'],
  ], [1.4, 6.2, 2.4], { statusCol: 2 }),

  // ======================= 4. REST OF PAGE 1 =======================
  H1('4. Rest of page 1'),
  P('Kept on purpose so every part of page 1 gets the same treatment: where the value comes from, scenarios, a standard, questions. Fill these in as we get to them.'),
  ...[
    ['4.1 Title line ("PLAN SHOWING SURVEY OF …")', 'Typed text on page 1', 'Not automated', 'Add the disposition number when there is one, e.g. "PAD SITE (MSL 123456) AND ACCESS ROAD (LOC 654321)", "PAD SITE (AMENDMENT TO MSL 123456) AND ACCESS ROAD (LOC 654321)", or "… ACCESS ROAD (AMENDMENT TO LOC 654321)" (note on 26182). Where do the numbers come from?'],
    ['4.2 WELL(S) DRILLED line', 'Template text; WNH fixes WELL / WELLS and moves it', 'Partly (WNH)', 'Wording for vertical / DD wells? Freehold wording lacks "THEORETIC".'],
    ['4.3 LS / Sec / Twp / Rge line and county', 'Fields from the Sur drawing properties (WNH writes them); county', 'Partly (WNH)', 'Where does the county come from? Which well\'s surface when centres are in more than one LS?'],
    ['4.4 ELEVATIONS note (ground at well centres)', TBD, 'Not automated', 'Which surface / points give the elevations? Order of wells?'],
    ['4.5 Legend', TBD, 'Not automated', TBD],
    ['4.6 Notes (scale factor, bearings, geo-referenced point)', 'CSF and coordinates (fields on 26182)', TBD, 'Which are fields already, and from which properties?'],
    ['4.7 Well coordinate table', 'ERCB and coordinate routines', TBD, TBD],
  ].flatMap(([h, src, auto, q]) => [H2(h), table(['Where the value comes from', 'Automated today', 'Scenarios', 'Standard', 'Questions'], [[src, auto, TBD, TBD, q]], [2.4, 1.4, 1.6, 1.6, 3])]),

  // ======================= APPENDICES =======================
  H1('Appendix A. How to test'),
  H2('A.1 WNH'),
  ...NL([
    'Open a **copy** of the job (never a production drawing on W:).',
    'Type `WNH`, read the Notes box, click **Write to page 1**.',
    'Compare with the issued page 1. If it\'s wrong, type `U` and record a scenario (section 1.3).',
    'Run the drill path list below and attach its output.',
    'If a drafter cleans the drawing to the standard, run WNH again and record both results.',
  ]),
  P('**Drill path list.** Paste into the command line in Model. It highlights every object WNH reads as a well and lists type, ends and length. The count should equal the number of wells.', { spacing: { before: 120, after: 80 } }),
  ...code([snippet]),
  H2('A.2 Regression jobs (run after every change)'),
  table(['Job', 'Expected'], [
    ['26345 (CVE, 4 wells)', 'CVE 100 HZ BERLRW 5-18-59-24, 4-18, 12-18, 13-18, all -59-24'],
    ['23022 R9 (Tourmaline, 3 new + 5 existing)', 'Same 8 lines as the issued plan: SMOKY / RESTHA, 102 on new 5-31 and the second 4-25, existing wells black'],
    ['26182 R3 (CVE, 4 wells)', 'CVE 100 HZ LELAND 15-22, 10-22, 103 11-22, 102 11-22 (needs the parked fix)'],
    ['26099 (Tourmaline, 4 wells)', '4 wells: 16-25, 8-25, 13-27, 12-27 SMOKY (needs the parked fix). Issued page 1 shows 100 but WNH leaves it out for Tourmaline: see Q8'],
    ['Fresh Well Site template', 'Asks which page 1, fills it, removes the placeholder'],
  ], [3.4, 6.6]),
  gap(),
  H2('A.3 ARTS'),
  B('Load the repo copy with APPLOAD on a copy of the drawing; run ARTS; compare all three tables with the issued plan and with the rules in 3.6.'),
  B('Expected: 26182 asks to split (Existing 1.437 / New 2.716) and asks the road width; 23022 asks to split (1.434 / 2.374); 23033 warns about the road Existing Cut; 26345 warns about the two copies; 26164 warns about more than one Prop-WS.'),

  H1('Appendix B. Glossary'),
  table(['Term', 'Meaning'], [
    ['LSD / LS', 'Legal subdivision: one of 16 parts of a section (about 400 m × 400 m)'],
    ['SEC-TWP-RGE-MER', 'Section, township, range, meridian (Alberta Township System)'],
    ['UWI event (100, 102…)', 'Part of the well identifier; the first well in an LSD is 100, later ones 102, 103'],
    ['HZ / DD', 'Horizontal / directionally drilled well'],
    ['Well centre / bottom hole', 'Surface location of the well / where the well ends underground'],
    ['Landing point (start of horizontal)', 'Where the well turns horizontal'],
    ['Strike area / field', 'AER area names used in well names (e.g. SMOKY, LELAND)'],
    ['OGCR s.13.020', 'Oil and Gas Conservation Rules section on well names (36 characters)'],
    ['CSF', 'Combined scale factor: converts grid distances to ground'],
    ['Dids layers', 'Imported existing disposition data (leases, rights-of-way, other)'],
    ['TWS / IA', 'Temporary workspace / incidental activity'],
    ['MSL, LOC, PLA, DML', 'Disposition types (mineral surface lease, licence of occupation, pipeline agreement, …)'],
    ['O:', 'Shared drive the office loads routines from'],
  ], [3, 7]),
];

const numberingConfig = [
  { reference: 'bul', levels: [
    { level: 0, format: LevelFormat.BULLET, text: '\u2022', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 540, hanging: 270 } } } },
    { level: 1, format: LevelFormat.BULLET, text: '\u2013', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 900, hanging: 270 } } } }] },
  ...numRefs.map(r => ({ reference: r, levels: [{ level: 0, format: LevelFormat.DECIMAL, text: '%1.', alignment: AlignmentType.LEFT, style: { paragraph: { indent: { left: 540, hanging: 300 } } } }] })),
];

const doc = new Document({
  creator: 'IGI', title: 'Wellsite Page 1 Automation',
  features: { updateFields: true },
  styles: {
    default: { document: { run: { font: FONT, size: 20 } } },
    paragraphStyles: [
      { id: 'Title', name: 'Title', basedOn: 'Normal', run: { font: FONT, size: 44, bold: true, color: '1F3864' }, paragraph: { spacing: { before: 0, after: 80 }, keepNext: true } },
      { id: 'Heading1', name: 'Heading 1', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: { font: FONT, size: 32, bold: true, color: '1F3864' }, paragraph: { spacing: { before: 0, after: 160 }, keepNext: true, outlineLevel: 0 } },
      { id: 'Heading2', name: 'Heading 2', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: { font: FONT, size: 24, bold: true, color: '2E5597' }, paragraph: { spacing: { before: 280, after: 100 }, keepNext: true, outlineLevel: 1 } },
      { id: 'Heading3', name: 'Heading 3', basedOn: 'Normal', next: 'Normal', quickFormat: true, run: { font: FONT, size: 21, bold: true, color: '404040' }, paragraph: { spacing: { before: 200, after: 80 }, keepNext: true, outlineLevel: 2 } },
    ],
  },
  numbering: { config: numberingConfig },
  sections: [{
    properties: { page: { size: { width: 12240, height: 15840 }, margin: { top: 1080, bottom: 1080, left: 1080, right: 1080 } } },
    footers: { default: new Footer({ children: [new Paragraph({ alignment: AlignmentType.RIGHT, children: [new TextRun({ text: 'Wellsite Page 1 Automation  |  page ', size: 16, color: '7F7F7F' }), new TextRun({ children: [PageNumber.CURRENT], size: 16, color: '7F7F7F' })] })] }) },
    children: body,
  }],
});
Packer.toBuffer(doc).then(b => { fs.writeFileSync(process.argv[2], b); console.log('written', b.length, 'figures', fig); });

