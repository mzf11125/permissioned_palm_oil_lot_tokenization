#!/usr/bin/env python3
"""Render the lot and claim records (plain labels) as a compact diagram (Fig. 3).

Style matches Fig. 2 and Fig. 4: sketchy rounded outlines, ochre tint for the two
claim boxes (signed off chain), teal tint for the lot record (on chain). The
plot fingerprint inputs are drawn as built off chain, only the 32 byte hash is
signed. Used counters and holder balances sit alongside the lot record.

Run:
  /usr/bin/python3 paper/figures/data_model.py

CairoSVG from /usr/bin/python3 converts the SVG to PDF, then Ghostscript rewrites it.
"""

from __future__ import annotations

import html
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import icons as I  # noqa: E402

SVG = HERE / "fig-data-model.svg"
PDF = HERE / "fig-data-model.pdf"

W, H = 252.0, 197.0

INK = I.INK
TINT_OFF = "#fbf4e4"   # signed off chain (same as Fig. 4 band)
TINT_ON = "#c3dedd"    # on chain (same as Fig. 4 band)
RULE = "#8c8c8c"
ROW_H = 10.0
TITLE_H = 14.0
FS = 7.0
SW = 1.1
FONT = "Helvetica"


def esc(v: str) -> str:
    return html.escape(v, quote=False)


def label(x, y, value, bold=False, anchor="start", italic=False, size=FS):
    wt = ' font-weight="bold"' if bold else ""
    st = ' font-style="italic"' if italic else ""
    return (f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="{FONT}" '
            f'font-size="{size}"{wt}{st} fill="{INK}">{esc(value)}</text>')


def hline(x1, x2, y, color=RULE, sw=0.4):
    return f'<line x1="{x1}" y1="{y}" x2="{x2}" y2="{y}" stroke="{color}" stroke-width="{sw}"/>'


def box(x, y, w, h, fill, stroke, seed, dash=""):
    d = I.wob(I.rrect_pts(x, y, w, h, 5), True, fill, 0.3, seed, SW,
              f'stroke-dasharray="{dash}"' if dash else "")
    return d.replace(f'stroke="{INK}"', f'stroke="{stroke}"')


def rows(x, y, w, names, bold_last=False, color=RULE):
    out = []
    for i, name in enumerate(names):
        ry = y + i * ROW_H
        if i > 0:
            out.append(hline(x + 2, x + w - 2, ry, color))
        out.append(label(x + 4, ry + 7.4, name, bold=bold_last and i == len(names) - 1))
    return "".join(out)


def titled(x, y, w, title, names, fill, stroke, seed, bold_last=False, dash=""):
    h = TITLE_H + ROW_H * len(names)
    return (box(x, y, w, h, fill, stroke, seed, dash)
            + label(x + w / 2, y + 10, title, bold=True, anchor="middle")
            + hline(x + 2, x + w - 2, y + TITLE_H, stroke, 0.6)
            + rows(x, y + TITLE_H, w, names, bold_last, stroke))


def main() -> None:
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
        f'viewBox="0 0 {W} {H}">',
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5" markerHeight="5" orient="auto">'
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="#444444"/></marker></defs>',
    ]
    top = 1.0
    cw = 68.0
    gx = 1.0 + cw + 6.0
    gw = W - 1.0 - gx
    colw = 62.0
    inner = ["Plot identifier", "Category", "Coordinates"]
    gh = TITLE_H + 10.5 + TITLE_H + ROW_H * (len(inner) + 1) + 4.0

    # Compliance claim (left), signed off chain.
    cf = ["Lot identifier", "Claim type", "Value", "Expiry", "One time counter"]
    s.append(box(1.0, top, cw, gh, TINT_OFF, I.OUT_ACC, 11))
    s.append(label(1.0 + cw / 2, top + 10, "Compliance claim", bold=True, anchor="middle"))
    s.append(hline(3.0, 1.0 + cw - 2, top + TITLE_H, I.OUT_ACC, 0.6))
    s.append(rows(1.0, top + TITLE_H, cw, cf, False, I.OUT_ACC))

    # Geospatial claim (right) with the built off chain plot inputs inside.
    gf = ["Lot identifier", "Verdict", "Rule version", "Expiry", "One time counter"]
    s.append(box(gx, top, gw, gh, TINT_OFF, I.OUT_ACC, 12))
    s.append(label(gx + gw / 2, top + 10, "Geospatial claim", bold=True, anchor="middle"))
    s.append(hline(gx + 2, gx + gw - 2, top + TITLE_H, I.OUT_ACC, 0.6))
    s.append(rows(gx, top + TITLE_H, colw, gf, False, I.OUT_ACC))
    nx = gx + colw + 3.0
    nw = gx + gw - 4.0 - nx
    cap_y = top + TITLE_H
    dx, dy = nx + 3.5, cap_y + 5.5
    s.append(f'<path d="M {dx-3.5} {dy} L {dx} {dy-2.5} L {dx+3.5} {dy} L {dx} {dy+2.5} z" '
             f'fill="{INK}"/>')
    s.append(label(dx + 6, cap_y + 8, "includes", italic=True))
    s.append(titled(nx, cap_y + 10.5, nw, "Built off chain", inner + ["Only 32 byte hash is signed"],
                    "#ffffff", I.OUT_ACC, 13, bold_last=True, dash="3 2"))

    # Lot record, on chain.
    ly = top + gh + 14.0
    left = ["Lot identifier", "Mass (kg)", "Origin fingerprint", "Frozen or not"]
    right = ["Created at", "Compliance claim fingerprint", "Claim expiry", "Verdict required"]
    lh = TITLE_H + ROW_H * 4
    s.append(box(1.0, ly, W - 2.0, lh, TINT_ON, I.ON_ACC, 14))
    s.append(label(W / 2, ly + 10, "Lot record", bold=True, anchor="middle"))
    s.append(hline(3.0, W - 3.0, ly + TITLE_H, I.ON_ACC, 0.6))
    half = (W - 2.0) / 2
    s.append(rows(1.0, ly + TITLE_H, half, left, False, I.ON_ACC))
    s.append(rows(1.0 + half, ly + TITLE_H, half, right, False, I.ON_ACC))
    s.append(f'<line x1="{1.0 + half}" y1="{ly + TITLE_H + 2}" x2="{1.0 + half}" '
             f'y2="{ly + lh - 2}" stroke="{I.ON_ACC}" stroke-width="0.4"/>')

    # Kept alongside the lot record (not inside it).
    ay = ly + lh + 5.0
    ah = TITLE_H + ROW_H
    s.append(box(1.0, ay, W - 2.0, ah, "#ffffff", I.ON_ACC, 15, "3 2"))
    s.append(label(W / 2, ay + 10, "Kept alongside the lot record, not inside it",
                   italic=True, anchor="middle"))
    s.append(hline(3.0, W - 3.0, ay + TITLE_H, I.ON_ACC, 0.6))
    s.append(label(1.0 + 4, ay + TITLE_H + 7.4, "Used counters"))
    s.append(label(1.0 + half + 4, ay + TITLE_H + 7.4, "Holder balances"))

    # One straight arrow per claim down to the lot, both labelled "lot id".
    for ax, y0 in [(1.0 + cw / 2, top + gh), (gx + 24, top + gh)]:
        s.append(f'<line x1="{ax}" y1="{y0 + 0.5}" x2="{ax}" y2="{ly - 0.5}" stroke="#444444" '
                 f'stroke-width="1" marker-end="url(#head)"/>')
        s.append(label(ax + 3, (y0 + ly) / 2 + 2.5, "lot id"))

    # Legend with the same two swatches.
    gy = ay + ah + 6.0
    s.append(box(1.0, gy, 12, 9, TINT_ON, I.ON_ACC, 21))
    s.append(label(17, gy + 7, "on chain"))
    s.append(box(70, gy, 12, 9, TINT_OFF, I.OUT_ACC, 22))
    s.append(label(86, gy + 7, "signed off chain"))
    s.append("</svg>")

    SVG.write_text("\n".join(s) + "\n", encoding="utf-8")
    converter = "import cairosvg,sys;cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    raw = PDF.with_suffix(".raw.pdf")
    subprocess.run(["/usr/bin/python3", "-c", converter, str(SVG), str(raw)], check=True)
    subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=pdfwrite",
                    "-dCompatibilityLevel=1.4", "-dEmbedAllFonts=true",
                    "-dSubsetFonts=true", f"-sOutputFile={PDF}", str(raw)], check=True)
    raw.unlink()
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
