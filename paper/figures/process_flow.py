#!/usr/bin/env python3
"""Illustrated palm oil process flow with token layer coverage (Fig. 2).

Original hand drawn style vector icons live in icons.py. SVG is generated in
pure Python, converted with cairosvg (/usr/bin/python3), then rewritten with
Ghostscript to drop the cairo transparency page group.

Run:
  /usr/bin/python3 paper/figures/process_flow.py
"""

from pathlib import Path
import html
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import icons as I  # noqa: E402

SVG = HERE / "fig-process-flow.svg"
PDF = HERE / "fig-process-flow.pdf"
W, H = 516.0, 205.0
GRAY = "#444444"


def esc(t):
    return html.escape(t, quote=False)


def text(x, y, value, size=8, bold=False, anchor="start", fill=I.INK, italic=False):
    wt = ' font-weight="bold"' if bold else ""
    st = ' font-style="italic"' if italic else ""
    return (f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="Helvetica" '
            f'font-size="{size}"{wt}{st} fill="{fill}">{esc(value)}</text>')


def card(x, y, w, h, fill, stroke, dash="", sw=1.1, seed=0):
    pts = I.rrect_pts(x, y, w, h, 6)
    d = I.wob(pts, True, fill, 0.35, seed, sw, f'stroke-dasharray="{dash}"' if dash else "")
    return d.replace(f'stroke="{I.INK}"', f'stroke="{stroke}"')


def arrow(x1, y1, x2, y2, dash=""):
    da = f' stroke-dasharray="{dash}"' if dash else ""
    return (f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{GRAY}" '
            f'stroke-width="1.1"{da} marker-end="url(#head)"/>')


# (number, title lines, detail lines, tag lines, outside the token?, icon)
STEPS = [
    (1, ["Harvest fresh"], ["fruit bunches"], ["geospatial layer"], True, I.fruit_bunch),
    (2, ["Collection ramp"], ["aggregation"], ["geospatial layer"], True, I.basket),
    (3, ["Mill extraction"], ["to crude palm oil"], ["geospatial layer"], True, I.mill),
    (4, ["Mint a lot"], ["creates the token and its", "origin fingerprint"],
     ["on chain"], False, I.mint_tag),
    (5, ["Bulking and storage"], [], ["storage only,", "no token action"], False, I.tank),
    (6, ["Transfer to a", "new holder"], [], ["needs a Pass verdict", "if flagged"],
     False, I.truck_lock),
    (7, ["Split into", "child lots"], [], ["needs a Pass verdict", "if flagged"],
     False, I.split_blocks),
    (8, ["Merge into", "a blend lot"], [], ["needs a Pass verdict", "if flagged"],
     False, I.merge_blocks),
    (9, ["Freeze"], ["stop movement during", "an investigation"], ["on chain"],
     False, I.snowflake),
    (10, ["Retire"], [], ["export or consume,", "no verdict needed"], False, I.ship),
]

BW, BH = 90.0, 70.0
GAP = (W - 1.0 - 5 * BW) / 4
X0 = 0.5


def block(lines, size, bold, fill, adv, y, cx, s):
    """Write centred lines from baseline y, return the baseline after the last line."""
    for ln in lines:
        s.append(text(cx, round(y, 2), ln, size, bold, "middle", fill))
        y += adv
    return y


def step_card(x, y, step):
    n, title, detail, tag, out, ic = step
    fill = I.OUT_CARD if out else I.ON_CARD
    acc = I.OUT_ACC if out else I.ON_ACC
    ttxt = I.OUT_TXT if out else I.ON_TXT
    cx = x + BW / 2
    s = [card(x, y, BW, BH, fill, acc, "", 1.2, n)]
    s.append(I.icon(ic(), cx + 4, y + 15, 0.78))
    s.append(f'<circle cx="{x + 10}" cy="{y + 10}" r="6.5" fill="{I.INK}"/>')
    s.append(text(x + 10, y + 12.8, str(n), 7.5, True, "middle", "white"))
    if out:
        tag = ["geospatial layer"]
    yy = y + 35
    blocks = [(title, 8.5, True, I.INK, 10), (detail, 7.5, False, I.INK, 9),
              (tag, 7, True, ttxt, 8.5)]
    first = True
    for lines, size, bold, colour, adv in blocks:
        if not lines:
            continue
        if not first:
            yy += 2
        yy = block(lines, size, bold, colour, adv, yy, cx, s)
        first = False
    return s


def main():
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
         f'viewBox="0 0 {W} {H}">',
         '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="5" '
         f'markerHeight="5" orient="auto"><path d="M 0 0 L 10 5 L 0 10 z" fill="{GRAY}"/>'
         '</marker></defs>',
         text(W / 2, 9, "Palm oil process flow and token layer coverage", 8.5, True, "middle")]
    top_y, bot_y = 12.0, 90.0
    xs = [X0 + i * (BW + GAP) for i in range(5)]
    for i, x in enumerate(xs):
        s += step_card(x, top_y, STEPS[i])
        if i < 4:
            s.append(arrow(x + BW + 1.5, top_y + BH / 2, xs[i + 1] - 1.5, top_y + BH / 2))
    bxs = xs[::-1]
    mid5 = xs[4] + BW / 2
    s.append(arrow(mid5, top_y + BH + 1, mid5, bot_y - 1))
    for i, x in enumerate(bxs):
        s += step_card(x, bot_y, STEPS[5 + i])
        if i < 4:
            s.append(arrow(x - 1.5, bot_y + BH / 2, bxs[i + 1] + BW + 1.5, bot_y + BH / 2))

    # Verifier box in the geospatial layer, dashed arrow up into step 6.
    pw, ph = 250.0, 28.0
    px, py = W - 0.5 - pw, 177.0
    pcx = px + pw / 2
    s.append(card(px, py, pw, ph, I.OUT_CARD, I.OUT_ACC, "3 2", 1.1, 77))
    s.append(I.icon(I.satellite(), px + 20, py + 14, 0.8))
    s.append(I.icon(I.stamp(), px + pw - 20, py + 14, 0.95))
    s.append(text(pcx, py + 10.5, "Geospatial layer: an external verifier", 7.5, True, "middle"))
    s.append(text(pcx, py + 19.5, "checks the plots and signs a Pass or Fail verdict",
                  7.5, False, "middle"))
    s.append(text(pcx, py + 26, "not done by this paper", 7, False, "middle", I.OUT_TXT,
                  italic=True))
    s.append(arrow(mid5, py - 1, mid5, bot_y + BH + 1, "4 2"))
    s.append(text(mid5 - 6, py - 5.5, "Pass verdict needed to move the lot", 7, False, "end"))

    # Legend, left of the verifier box.
    s.append(card(0.5, 168, 14, 11, I.OUT_CARD, I.OUT_ACC, "", 1.0, 91))
    s.append(text(20, 176.5, "geospatial layer: plots, harvest and mill, outside the token", 8))
    s.append(card(0.5, 181, 14, 11, I.ON_CARD, I.ON_ACC, "", 1.0, 92))
    s.append(text(20, 189.5, "recorded on the blockchain", 8))
    s.append(arrow(0.5, 199.5, 22, 199.5, "4 2"))
    s.append(text(28, 202.5, "dashed arrow: signed verdict from the external verifier", 8))
    s.append("</svg>")
    SVG.write_text("\n".join(s) + "\n", encoding="utf-8")

    conv = "import cairosvg,sys;cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    raw = PDF.with_suffix(".raw.pdf")
    subprocess.run(["/usr/bin/python3", "-c", conv, str(SVG), str(raw)], check=True)
    subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=pdfwrite",
                    "-dCompatibilityLevel=1.4", "-dEmbedAllFonts=true",
                    "-dSubsetFonts=true", f"-sOutputFile={PDF}", str(raw)], check=True)
    raw.unlink()
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
