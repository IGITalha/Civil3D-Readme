# Makes P1NAMES-Quick-Guide.pdf (the drafters' 2-page guide).
# Run: python P1NAMES-Quick-Guide.py   (needs: pip install reportlab)
import os
from reportlab.lib.pagesizes import letter
from reportlab.lib.colors import HexColor, white
from reportlab.lib.units import inch
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_LEFT
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (BaseDocTemplate, Frame, PageTemplate, Paragraph, Spacer,
                                Table, TableStyle, KeepTogether, PageBreak)

F = "C:/Windows/Fonts/"
pdfmetrics.registerFont(TTFont("Ar", F + "arial.ttf"))
pdfmetrics.registerFont(TTFont("ArB", F + "arialbd.ttf"))
pdfmetrics.registerFont(TTFont("ArI", F + "ariali.ttf"))
pdfmetrics.registerFontFamily("Ar", normal="Ar", bold="ArB", italic="ArI", boldItalic="ArB")

NAVY, BLUE, RED, AMBER, GREEN = (HexColor(c) for c in ("#1F2A44", "#2F6FDE", "#C62828", "#B26A00", "#2E7D32"))
GREY, LINE, SOFT, REDBG, GRNBG = (HexColor(c) for c in ("#5A6372", "#D7DCE3", "#F3F5F8", "#FDECEC", "#EAF5EA"))

body = ParagraphStyle("b", fontName="Ar", fontSize=10, leading=13.5, textColor=NAVY)
small = ParagraphStyle("s", parent=body, fontSize=9, leading=12)
h2 = ParagraphStyle("h2", parent=body, fontName="ArB", fontSize=13, leading=16, textColor=BLUE, spaceBefore=10, spaceAfter=5)
cell = ParagraphStyle("c", parent=body, fontSize=9, leading=11.5)
cellb = ParagraphStyle("cb", parent=cell, fontName="ArB")

W, H = letter
M = 0.6 * inch


def page(c, doc):
    c.saveState()
    c.setFillColor(NAVY); c.rect(0, H - 0.85 * inch, W, 0.85 * inch, fill=1, stroke=0)
    c.setFillColor(white); c.setFont("ArB", 18); c.drawString(M, H - 0.5 * inch, "P1NAMES: page 1 header in one command")
    c.setFont("Ar", 10); c.drawString(M, H - 0.7 * inch, "Quick guide for drafters  ·  Civil 3D 2026  ·  Integrated Geomatics")
    c.setFillColor(GREY); c.setFont("Ar", 8)
    c.drawString(M, 0.4 * inch, "Questions or a job it gets wrong: tell Talha.")
    c.drawRightString(W - M, 0.4 * inch, f"Page {doc.page} of 2")
    c.restoreState()


def P(t, s=body): return Paragraph(t, s)


def table(rows, widths, head=True, bg=None):
    t = Table(rows, colWidths=widths)
    st = [("VALIGN", (0, 0), (-1, -1), "TOP"), ("GRID", (0, 0), (-1, -1), 0.5, LINE),
          ("TOPPADDING", (0, 0), (-1, -1), 4), ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
          ("LEFTPADDING", (0, 0), (-1, -1), 5), ("RIGHTPADDING", (0, 0), (-1, -1), 5)]
    if head: st += [("BACKGROUND", (0, 0), (-1, 0), SOFT)]
    if bg: st += bg
    t.setStyle(TableStyle(st)); return t


def box(flow, color, bgc):
    t = Table([[flow]], colWidths=[W - 2 * M])
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), bgc), ("LINEBEFORE", (0, 0), (0, -1), 3, color),
                           ("LEFTPADDING", (0, 0), (-1, -1), 9), ("TOPPADDING", (0, 0), (-1, -1), 6),
                           ("BOTTOMPADDING", (0, 0), (-1, -1), 6)]))
    return t


def steps(items):
    rows = [[P(f"<font color='#2F6FDE'><b>{i}</b></font>", ParagraphStyle("n", parent=body, fontSize=14, leading=16)), P(x)]
            for i, x in enumerate(items, 1)]
    t = Table(rows, colWidths=[0.35 * inch, W - 2 * M - 0.35 * inch])
    t.setStyle(TableStyle([("VALIGN", (0, 0), (-1, -1), "TOP"), ("BOTTOMPADDING", (0, 0), (-1, -1), 4), ("LEFTPADDING", (0, 0), (-1, -1), 0)]))
    return t


s = []
s.append(P("P1NAMES reads your drawing and writes the page 1 header for you: the well names, the DRILLED line(s), "
           "the LS line and the county. <b>It can only read what is drawn the standard way</b>, so the drawing comes first."))

s.append(P("1. Before you run it", h2))
s.append(steps([
    "<b>Type WNHLAYERS.</b> It adds the layers below if the drawing doesn't have them (it never changes existing ones).",
    "<b>Drawing properties:</b> set <b>Operator</b> (the client, e.g. TOURMALINE, CVE) and the coordinate system "
    "(<b>UTM83-11</b> or <b>UTM83-12</b>, with MAPCSASSIGN).",
    "<b>Draw the wells on the right layers</b> (table below).",
]))

s.append(P("2. What goes on which layer", h2))
lw = [1.55 * inch, W - 2 * M - 1.55 * inch]
s.append(table([
    [P("Layer", cellb), P("What goes on it", cellb)],
    [P("Drill Path - HZ", cellb), P("Each <b>horizontal</b> well: <b>one</b> polyline (or one line) from the well centre to the bottom hole.", cell)],
    [P("Drill Path - DD", cellb), P("Each <b>directional</b> well, drawn the same way.", cell)],
    [P("Topo-WC-Symbols", cellb), P("Well centre symbol, <b>only at the pad end</b> of each new well.", cell)],
    [P("Topo-BH-Symbols", cellb), P("Bottom hole symbol at the <b>far end</b> of each path. Vertical well: put it on the well centre (no path).", cell)],
    [P("Topo-WC-Future", cellb), P("Future well centres. They are left off page 1.", cell)],
    [P("Topo-WH-Existing", cellb), P("<b>Every</b> existing wellhead on the pad, even old ones. A missing one = missing from page 1 and its 100/102 number not counted.", cell)],
    [P("Prop-WS", cellb), P("The pad, as <b>one closed polyline</b>. Anything outside it is ignored.", cell)],
    [P("ATS Lines", cellb), P("Calc'd section and quarter lines. Near a line, they decide the LSD.", cell)],
], lw))
s.append(Spacer(1, 4))
s.append(P("The old <b>Drill Path</b> layer must be <b>empty</b>: move every path to <b>- HZ</b> or <b>- DD</b>.", small))

s.append(P("3. Drill paths: do and don't", h2))
half = (W - 2 * M) / 2
dos = P("<font color='#2E7D32'><b>DO</b></font><br/>"
        "• One polyline per well (drawn in pieces? <b>JOIN</b> them)<br/>"
        "• One straight LINE is fine too<br/>"
        "• <b>Start on the well centre, end on the bottom hole</b>, snapped (within 1 m)<br/>"
        "• <b>One symbol per spot</b>", cell)
donts = P("<font color='#C62828'><b>DON'T</b></font><br/>"
          "• Old 2D/3D polylines (fix: <b>CONVERTPOLY</b>)<br/>"
          "• Pieces that meet away from the well centre<br/>"
          "• A well centre symbol at <b>both</b> ends<br/>"
          "• <b>Two symbols stacked on one spot</b> (looks like one on screen!)<br/>"
          "• Bottom hole symbol 0.5 to 5 m off the path's end", cell)
s.append(table([[dos, donts]], [half, half], head=False,
               bg=[("BACKGROUND", (0, 0), (0, 0), GRNBG), ("BACKGROUND", (1, 0), (1, 0), REDBG)]))
s.append(Spacer(1, 6))
s.append(box(P("<b>Tip: hidden stacked symbols.</b> Set <b>SELECTIONCYCLING</b> to <b>2</b> and click the symbol. "
               "If a list pops up, there's more than one object there: delete the extra one.", small), AMBER, HexColor("#FFF6E5")))

s.append(P("You don't draw these: P1NAMES works them out", h2))
s.append(P("LSD and road allowance · strike area · 100 / 102 / 103 numbering (counts every well in the LSD) · "
           "names of existing wells (from AER) · county (County property or the job's PLSR).", small))

s.append(PageBreak())

s.append(P("4. Run it", h2))
s.append(steps([
    "Open the job drawing and type <b>P1NAMES</b>. A window opens.",
    "<b>Fix the red box first</b> (if there is one), see below.",
    "Check the <b>wells</b>, the <b>header text</b> and the <b>preview</b>.",
    "Click <b>Write on to Page 1</b>. The header follows your cursor on page 1: <b>click where it goes</b>. "
    "(Enter or Esc leaves it where the old header was. <b>U</b> undoes it.)",
]))

s.append(P("5. The window, part by part", h2))
ww = [1.6 * inch, W - 2 * M - 1.6 * inch]
s.append(table([
    [P("Part", cellb), P("What to do", cellb)],
    [P("<font color='#C62828'>Red box:</font> things to fix", cellb),
     P("Each line says what's wrong and where.<br/>"
       "• <b>Zoom to it</b>: closes the window and zooms to the spot. Fix it, then run P1NAMES again "
       "(your typed title, county and DRILLED lines are kept).<br/>"
       "• <b>Re-check drawing</b>: reads the drawing again without closing.<br/>"
       "• You <b>can</b> write without fixing: wells with a problem are just left off. Your call.", cell)],
    [P("Wells", cellb),
     P("Drag <b>≡</b> (or ▲ ▼) to set the page 1 order; 102 / 103 follow the order. "
       "You can type over a name (it's marked \"typed in\").<br/>"
       "<b>CHECK</b> note under a well = it isn't sure (e.g. close to an LSD line). Compare with the client's info.", cell)],
    [P("Header text", cellb),
     P("<b>Title:</b> pick a quick button (Well site, Pad site and access road, Well centres (MSL) …) or type it.<br/>"
       "<b>DRILLED lines:</b> each one is a drop-down (WELL / WELLS / EXISTING WELL(S) + HORIZONTALLY / "
       "DIRECTIONALLY / VERTICALLY), or type your own. <b>+ Add a DRILLED line</b> for a second line "
       "(e.g. HZ wells and a DD well); <b>x</b> removes one.<br/>"
       "<b>County:</b> filled from the drawing or the PLSR. If it's empty, type it.", cell)],
    [P("Preview", cellb), P("Exactly what will be written on page 1.", cell)],
    [P("Good to know", cellb), P("Information only (e.g. \"wellhead outside the pad: ignored\"). Nothing to fix.", cell)],
    [P("Bottom line", cellb),
     P("<font color='#C62828'>Red</font> = can't write yet (it says why). "
       "<font color='#B26A00'>Amber</font> = problems not fixed, you can still write. "
       "<font color='#2E7D32'>Green</font> = ready.", cell)],
], ww))

s.append(P("Common messages", h2))
s.append(table([
    [P("It says", cellb), P("Do this", cellb)],
    [P("Both ends are on a well centre symbol", cell), P("Delete the extra well centre symbol at the bottom hole end.", cell)],
    [P("Hidden duplicate at …", cell), P("Two blocks are stacked there. Delete the one on <b>Topo-WC-Symbols</b>.", cell)],
    [P("Pieces meet …", cell), P("<b>JOIN</b> the pieces into one polyline.", cell)],
    [P("2D / 3D polyline", cell), P("<b>CONVERTPOLY</b> (Light) on the path.", cell)],
    [P("Bottom hole symbol near the end of the path", cell), P("Snap the symbol and the path's end together.", cell)],
], [2.6 * inch, W - 2 * M - 2.6 * inch]))

s.append(Spacer(1, 12))
s.append(box(P("<b>Always check the header against the plan before it goes out.</b> P1NAMES does the typing; "
               "you are still the one signing off.", body), RED, REDBG))

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "P1NAMES-Quick-Guide.pdf")
doc = BaseDocTemplate(out, pagesize=letter, leftMargin=M, rightMargin=M, topMargin=1.1 * inch, bottomMargin=0.7 * inch,
                      title="P1NAMES quick guide", author="Integrated Geomatics")
doc.addPageTemplates([PageTemplate(frames=[Frame(M, 0.7 * inch, W - 2 * M, H - 1.8 * inch, id="f")], onPage=page)])
doc.build(s)
print(out)
