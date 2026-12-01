// Writes one HTML file per diagram (inline SVG). Rendered to PNG with Edge headless.
const fs = require('fs');
const out = process.argv[2];
const INK = '#1f2937', QUIET = '#6b7280', EDGE = '#9ca3af', ACC = '#2563eb', ACCF = '#dbeafe',
  GOOD = '#16a34a', BAD = '#dc2626', WARN = '#d97706', FILL = '#f3f4f6';

const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const T = (x, y, s, o = {}) => `<text x="${x}" y="${y}" font-size="${o.size || 15}" font-weight="${o.bold ? 700 : 400}" fill="${o.fill || INK}" text-anchor="${o.anchor || 'middle'}">${esc(s)}</text>`;
const box = (x, y, w, h, o = {}) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="8" fill="${o.fill || 'white'}" stroke="${o.stroke || EDGE}" stroke-width="${o.sw || 1.5}"/>`;
const arrow = (d, c = EDGE, dash) => `<path d="${d}" fill="none" stroke="${c}" stroke-width="1.8" ${dash ? 'stroke-dasharray="6 5"' : ''} marker-end="url(#a${c.slice(1)})"/>`;
const defs = [EDGE, ACC, BAD, GOOD, INK].map(c => `<marker id="a${c.slice(1)}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0 0L10 5L0 10z" fill="${c}"/></marker>`).join('');
// multi-line text centred in a box
const lines = (cx, y, arr, o = {}) => arr.map((s, i) => T(cx, y + i * (o.lh || 19), s, { ...o, bold: o.bold && i === 0, size: i === 0 ? (o.size || 15) : (o.size2 || 13), fill: i === 0 ? INK : QUIET })).join('');

function page(name, w, h, svg) {
  fs.writeFileSync(`${out}/${name}.html`, `<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;background:#fff}svg{display:block;font-family:Arial,Helvetica,sans-serif}</style></head><body><svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${defs}</defs>${svg}</svg></body></html>`);
  fs.appendFileSync(`${out}/list.txt`, `${name} ${w} ${h}\n`);
}
fs.writeFileSync(`${out}/list.txt`, '');

// ---------- D1 how we work ----------
{
  const steps = [['1. Find', 'testers run the', 'command on real jobs'], ['2. Ask', 'drafters say why it', 'is drafted that way'], ['3. Standard', 'agree layers, object', 'types, drafting rules'], ['4. Build', 'command follows the', 'standard, warns if not'], ['5. Test twice', 'messy drawing, then', 'cleaned drawing'], ['6. Release', 'copy to O: when tests', 'pass and agreed']];
  let s = T(20, 32, 'Every command goes through the same six steps before it reaches O:', { anchor: 'start', bold: true, size: 18 });
  steps.forEach((st, i) => {
    const x = 20 + i * 163, last = i === 5;
    s += box(x, 60, 145, 92, last ? { fill: ACCF, stroke: ACC, sw: 2 } : {});
    s += lines(x + 72.5, 90, st, { bold: true, size: 16 });
    if (i < 5) s += arrow(`M${x + 147} 106H${x + 161}`);
  });
  s += arrow('M747 154V196H92V156', ACC, true);
  s += T(420, 214, 'a new scenario found in testing goes back to step 1', { fill: ACC, size: 14 });
  page('d1_process', 1000, 230, s);
}

// ---------- D2 WNH flow ----------
{
  let s = T(20, 30, 'WNH reads the drawing, builds the names, and you check them before it writes', { anchor: 'start', bold: true, size: 18 });
  s += T(130, 62, 'READS (drawing + data)', { bold: true, fill: QUIET, size: 13 }) + T(500, 62, 'WORKS OUT', { bold: true, fill: QUIET, size: 13 }) + T(870, 62, 'WRITES', { bold: true, fill: QUIET, size: 13 });
  const ins = [['Drill Path', 'lines / polylines = new wells'], ['10-Section Labels', 'section no. + Twp-Rge-Mer'], ['ERCB Wells / well_bore', 'existing wells on the pad'], ['Drawing properties', 'Operator, HZ or DD'], ['Strike Areas.txt', 'AER strike area per section'], ['Client table (.lsp)', 'show 100? list existing?']];
  ins.forEach((t, i) => { const y = 76 + i * 64; s += box(20, y, 220, 52) + lines(130, y + 22, t, { bold: true }); s += arrow(`M242 ${y + 26}H${i < 3 ? 368 : 368}`); });
  const st = ['1. Wells: well centre → bottom hole', '2. Legal location (LSD 4 × 4)', '3. UWI 100 / 102 / 103', '4. Strike area per bottom hole', '5. Name, max 36 characters', '6. Window: you check + order'];
  s += box(370, 76, 260, 372, { fill: FILL });
  st.forEach((t, i) => { s += box(386, 90 + i * 59, 228, 44, i === 5 ? { fill: ACCF, stroke: ACC, sw: 2 } : {}) + T(500, 117 + i * 59, t, { size: 14, bold: i === 5 }); if (i < 5) s += arrow(`M500 ${135 + i * 59}V${148 + i * 59}`); });
  const outs = [['Page 1 name lines', 'one per well, new = blue'], ['WELL / WELLS', 'line moved + corrected'], ['Sur / BH properties', 'feed the LS line fields']];
  outs.forEach((t, i) => { const y = 150 + i * 90; s += box(760, y, 220, 56, { stroke: ACC, sw: 2 }) + lines(870, y + 24, t, { bold: true }); s += arrow(`M632 ${262}C700 262 700 ${y + 28} 758 ${y + 28}`, ACC); });
  s += T(870, 440, 'one U undoes it all', { fill: QUIET, size: 13 });
  page('d2_wnh_flow', 1000, 470, s);
}

// ---------- D3 drill path styles ----------
{
  let s = T(20, 30, 'Three ways drafters draw a drill path, and the names WNH makes', { anchor: 'start', bold: true, size: 18 });
  s += T(760, 66, 'O: now', { bold: true }) + T(880, 66, 'with fix', { bold: true }) + T(820, 84, 'names per well', { fill: QUIET, size: 13 });
  s += `<line x1="20" x2="980" y1="96" y2="96" stroke="#e5e7eb"/>`;
  const rows = [['One polyline', '26345, 23022', '1', 'poly'], ['Polyline + lines on top', '26182', '3', 'both'], ['Separate lines, end to end', '26099', '2 to 3', 'lines']];
  rows.forEach((r, i) => {
    const y = 140 + i * 80;
    s += T(20, y - 6, r[0], { anchor: 'start', bold: true, size: 16 }) + T(20, y + 14, r[1], { anchor: 'start', fill: QUIET, size: 13 });
    if (r[3] !== 'lines') s += `<path d="M330 ${y}L440 ${y - 22}L690 ${y - 22}" fill="none" stroke="${ACC}" stroke-width="3.5"/>`;
    if (r[3] === 'both') s += `<path d="M330 ${y + 8}L440 ${y - 14}" fill="none" stroke="${BAD}" stroke-width="1.8" stroke-dasharray="6 5"/><path d="M440 ${y - 14}L690 ${y - 14}" fill="none" stroke="${BAD}" stroke-width="1.8" stroke-dasharray="6 5"/>`;
    if (r[3] === 'lines') s += `<path d="M330 ${y}L436 ${y - 21}" fill="none" stroke="${INK}" stroke-width="2.5"/><path d="M444 ${y - 22}L690 ${y - 22}" fill="none" stroke="${INK}" stroke-width="2.5"/><circle cx="440" cy="${y - 22}" r="4.5" fill="white" stroke="${INK}" stroke-width="1.5"/>`;
    s += `<circle cx="330" cy="${y}" r="6" fill="${INK}"/><circle cx="690" cy="${y - 22}" r="6" fill="${INK}"/>`;
    s += T(760, y - 6, r[2], { size: 17, bold: true, fill: r[2] === '1' ? INK : BAD }) + T(880, y - 6, '1', { size: 17, bold: true, fill: GOOD });
  });
  s += T(330, 372, 'well centre', { fill: QUIET, size: 13 }) + T(440, 372, 'landing point', { fill: QUIET, size: 13 }) + T(690, 372, 'bottom hole', { fill: QUIET, size: 13 });
  s += `<line x1="20" x2="60" y1="404" y2="404" stroke="${ACC}" stroke-width="3.5"/>` + T(68, 409, 'polyline', { anchor: 'start', size: 13, fill: QUIET });
  s += `<line x1="160" x2="200" y1="404" y2="404" stroke="${INK}" stroke-width="2.5"/>` + T(208, 409, 'line', { anchor: 'start', size: 13, fill: QUIET });
  s += `<line x1="270" x2="310" y1="404" y2="404" stroke="${BAD}" stroke-width="1.8" stroke-dasharray="6 5"/>` + T(318, 409, 'extra line drawn on top of the polyline', { anchor: 'start', size: 13, fill: QUIET });
  page('d3_paths', 1000, 425, s);
}

// ---------- D4 LSD grid ----------
{
  let s = T(20, 30, 'A section splits 4 × 4 into 16 LSDs, numbered back and forth from the south-east', { anchor: 'start', bold: true, size: 18 });
  const nums = [[13, 14, 15, 16], [12, 11, 10, 9], [5, 6, 7, 8], [4, 3, 2, 1]];
  const x0 = 60, y0 = 60, c = 70;
  nums.forEach((row, r) => row.forEach((n, k) => { s += `<rect x="${x0 + k * c}" y="${y0 + r * c}" width="${c}" height="${c}" fill="${n === 1 ? ACCF : 'white'}" stroke="${EDGE}"/>` + T(x0 + k * c + 35, y0 + r * c + 42, n, { size: 20, bold: true }); }));
  s += `<rect x="${x0}" y="${y0}" width="${4 * c}" height="${4 * c}" fill="none" stroke="${INK}" stroke-width="2.5"/>`;
  s += arrow(`M${x0 + 4 * c + 30} ${y0 + 200}V${y0 + 70}`, INK) + T(x0 + 4 * c + 30, y0 + 56, 'N', { bold: true });
  const notes = ['1. Find the nearest 10-Section Labels text:', '    section number, Twp-Rge-Mer, section centre.', '2. Neighbouring labels (1.2–2.1 km away) show', '    which way is north and east (handles rotation).', '3. Place the point in the 4 × 4 grid → LSD.', '4. Under 25 m from an LSD line → warning', '    (check the LS, or a road allowance).', '', 'Name uses the BOTTOM HOLE location.', 'Sur properties use the WELL CENTRE location.'];
  notes.forEach((t, i) => { s += T(450, 90 + i * 25, t, { anchor: 'start', size: 15, fill: i >= 8 ? ACC : INK, bold: i >= 8 }); });
  page('d4_lsd', 1000, 360, s);
}

// ---------- D5 area tables ----------
{
  let s = T(20, 30, 'Every area table is measured from the same polylines, so the totals must agree', { anchor: 'start', bold: true, size: 18 });
  s += T(500, 60, 'MODEL SPACE: closed polylines (the one source)', { bold: true, fill: QUIET, size: 13 });
  const src = [['Prop-WS', 'site'], ['Prop-AR', 'access road'], ['Prop-RW / Riser', 'right-of-way'], ['Workspace layers', 'TWS, borrow pit'], ['Existing Disp.', 'already disposed'], ['Existing Cut', 'already cleared'], ['Wetland', 'wetland data']];
  src.forEach((t, i) => { const x = 20 + i * 138; s += box(x, 72, 130, 52, i < 3 ? { fill: ACCF, stroke: ACC } : i === 3 ? { fill: '#fef3c7', stroke: WARN } : {}) + lines(x + 65, 94, t, { bold: true, size: 14, size2: 12 }); });
  s += box(200, 168, 360, 66, { fill: ACCF, stroke: ACC, sw: 2.5 }) + lines(380, 195, ['AREA REQUIRED  (the base)', 'Prop-* only, never incidental activities'], { bold: true, size: 17 });
  [85, 223, 361].forEach(cx => { s += arrow(`M${cx} 126C${cx} 146 380 146 380 166`, ACC); });
  const tabs = [['DISPOSITION AREAS', 'Outside + Within existing', '+ Existing Disp. + workspaces', '= AR total + IA total'], ['TIMBER SALVAGE', 'New cut + Existing cut', '+ Existing Cut + workspaces', '= AR total + IA total'], ['UPLAND / WETLAND', 'Upland + Wetland', '+ Wetland', '= AR total'], ['INCIDENTAL ACTIVITIES', 'one row per workspace', 'workspaces only', '= IA part of Disp. / Timber']];
  tabs.forEach((t, i) => {
    const x = 20 + i * 245;
    s += box(x, 300, 225, 106, { stroke: INK }) + T(x + 112.5, 326, t[0], { bold: true, size: 15 }) + T(x + 112.5, 348, t[1], { fill: QUIET, size: 13 }) + T(x + 112.5, 368, t[2], { fill: WARN, size: 13 }) + T(x + 112.5, 392, t[3], { fill: GOOD, size: 14, bold: true });
    if (i < 3) s += arrow(`M380 236C380 268 ${x + 112.5} 268 ${x + 112.5} 298`, ACC);
  });
  s += arrow('M499 126C640 180 860 200 857 298', WARN, true) + T(872, 250, 'workspaces', { fill: WARN, size: 13, anchor: 'start' });
  s += T(500, 436, 'Hectares must match exactly (to 0.001). Acres may differ by 0.01 because each row is rounded.', { fill: INK, size: 14 });
  page('d5_tables', 1000, 456, s);
}

// ---------- D6 existing meanings ----------
{
  let s = T(20, 30, '"Existing" means three different things, so the same pad splits three ways', { anchor: 'start', bold: true, size: 18 });
  s += T(20, 52, 'Sample extension plan (26182 R3): pad = 4.153 ha', { anchor: 'start', fill: QUIET, size: 14 });
  const X = v => 300 + v / 4.153 * 660;
  const rows = [['Area Required', 'old lease being reused', 1.436, 'Pad Site (Existing) 1.436', 'Pad Site (New) 2.717'], ['Disposition Areas', 'inside ANY disposition', 1.617, 'Within Existing 1.617', 'Outside Existing 2.536'], ['Timber Salvage', 'ground already cleared', 1.672, 'Existing Cut 1.672', 'New Cut 2.481']];
  rows.forEach((r, i) => {
    const y = 80 + i * 70;
    s += T(20, y + 20, r[0], { anchor: 'start', bold: true, size: 16 }) + T(20, y + 40, r[1], { anchor: 'start', fill: QUIET, size: 13 });
    s += `<rect x="300" y="${y}" width="${X(r[2]) - 300}" height="44" fill="#e5e7eb" stroke="${EDGE}"/><rect x="${X(r[2])}" y="${y}" width="${960 - X(r[2])}" height="44" fill="${ACCF}" stroke="${ACC}"/>`;
    s += T((300 + X(r[2])) / 2, y + 27, r[3], { size: 14, bold: true }) + T((X(r[2]) + 960) / 2, y + 27, r[4], { size: 14, bold: true });
  });
  s += T(20, 300, 'Each row adds up to the same 4.153 ha.', { anchor: 'start', size: 14, fill: QUIET });
  s += T(20, 322, 'Within Existing (1.617) is never less than Pad Site (Existing) (1.436): the old lease is always a disposition.', { anchor: 'start', size: 14, fill: QUIET });
  page('d6_existing', 1000, 340, s);
}
console.log('ok');

