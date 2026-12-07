#!/usr/bin/env python3
"""Render the lot and claim records (plain labels) as a compact class style diagram.

The diagram is generated directly as SVG. There is no graph layout dependency and
no tool footer. Lot is the on chain record in the middle. ComplianceClaim and
GeospatialClaim are signed off chain and feed the lot gate. PlotCommitment is
nested inside GeospatialClaim. The former ClaimGate and TokenBalance boxes are
folded into field labels on Lot. The Lot compartment is light gray to mark it as on chain.

Run:
  /usr/bin/python3 paper/figures/data_model.py

CairoSVG from /usr/bin/python3 converts the SVG to PDF. No packages are installed.
"""

from __future__ import annotations

import html
import subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
SVG = HERE / "fig-data-model.svg"
PDF = HERE / "fig-data-model.pdf"

# Canvas sized to the compact diagram so LaTeX does not leave tall white space.
W, H = 252.0, 177.0

BLACK = "black"
WHITE = "white"
ON_CHAIN = "#e6e6e6"
RULE = "#8c8c8c"
ROW_H = 10.0
TITLE_H = 14.0
FS = 7.0
SW = 0.8
FONT = "Helvetica, Arial, sans-serif"


def esc(value: str) -> str:
    return html.escape(value, quote=False)


def label(x: float, y: float, value: str, bold: bool = False,
          anchor: str = "start", size: float = FS, italic: bool = False) -> str:
    weight = ' font-weight="bold"' if bold else ""
    style = ' font-style="italic"' if italic else ""
    return (
        f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="{FONT}" '
        f'font-size="{size}"{weight}{style} fill="{BLACK}">{esc(value)}</text>'
    )


def hline(x1: float, x2: float, y: float, color: str = RULE, sw: float = 0.4) -> str:
    return f'<line x1="{x1}" y1="{y}" x2="{x2}" y2="{y}" stroke="{color}" stroke-width="{sw}"/>'


def frame(x: float, y: float, w: float, h: float, fill: str) -> str:
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" '
            f'stroke="{BLACK}" stroke-width="{SW}"/>')


def rows(x: float, y: float, w: float, names: list[str]) -> str:
    """Field rows drawn as text with thin separators, so no edge is stroked twice."""
    out = []
    for i, name in enumerate(names):
        ry = y + i * ROW_H
        if i > 0:
            out.append(hline(x, x + w, ry))
        out.append(label(x + 3, ry + 7.4, name))
    return "".join(out)


def arrow(x1: float, x2: float, y: float, text: str) -> str:
    mid = (x1 + x2) / 2
    return (
        f'<line x1="{x1}" y1="{y}" x2="{x2}" y2="{y}" stroke="{BLACK}" '
        f'stroke-width="{SW}" marker-end="url(#head)"/>'
        + label(mid, y - 2.5, text, anchor="middle")
    )


def simple_box(x: float, y: float, w: float, title: str, fields: list[str],
               on_chain: bool = False) -> str:
    h = TITLE_H + ROW_H * len(fields)
    return (frame(x, y, w, h, ON_CHAIN if on_chain else WHITE)
            + label(x + w / 2, y + 10, title, bold=True, anchor="middle")
            + hline(x, x + w, y + TITLE_H, BLACK, SW)
            + rows(x, y + TITLE_H, w, fields))


def main() -> None:
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
        f'viewBox="0 0 {W} {H}">',
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5" markerHeight="5" orient="auto">'
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="{BLACK}"/></marker></defs>',
    ]
    top = 1.0
    # Compliance claim (left), Geospatial claim with the nested plot fingerprint (right).
    cw = 68.0
    s.append(simple_box(1.0, top, cw, "Compliance claim",
                        ["Lot identifier", "Claim type", "Value", "Expiry", "One time counter"]))
    gx = 1.0 + cw + 8.0
    gw = W - 1.0 - gx
    colw = 72.0
    fields = ["Lot identifier", "Verdict (Pass or Fail)", "Rule version", "Expiry",
              "One time counter"]
    inner_fields = ["Plot identifier", "Category", "Plot coordinates (scaled)", "Fingerprint"]
    gh = TITLE_H + 10.5 + TITLE_H + ROW_H * len(inner_fields) + 3.0
    s.append(frame(gx, top, gw, gh, WHITE))
    s.append(label(gx + gw / 2, top + 10, "Geospatial claim", bold=True, anchor="middle"))
    s.append(hline(gx, gx + gw, top + TITLE_H, BLACK, SW))
    s.append(rows(gx, top + TITLE_H, colw, fields))
    nx = gx + colw + 3.0
    nw = gx + gw - 3.0 - nx
    cap_y = top + TITLE_H
    dx, dy = nx + 3.5, cap_y + 5.5
    s.append(f'<path d="M {dx-3.5} {dy} L {dx} {dy-2.5} L {dx+3.5} {dy} L {dx} {dy+2.5} z" '
             f'fill="{BLACK}"/>')
    s.append(label(dx + 6, cap_y + 8, "nested", italic=True))
    s.append(simple_box(nx, cap_y + 10.5, nw, "Plot fingerprint", inner_fields))

    # Lot record, two columns of fields, on chain.
    ly = top + gh + 15.0
    lh = TITLE_H + ROW_H * 5
    s.append(frame(1.0, ly, W - 2.0, lh, ON_CHAIN))
    s.append(label(W / 2, ly + 10, "Lot record", bold=True, anchor="middle"))
    s.append(hline(1.0, W - 1.0, ly + TITLE_H, BLACK, SW))
    half = (W - 2.0) / 2
    s.append(rows(1.0, ly + TITLE_H, half,
                  ["Lot identifier", "Mass (kg)", "Origin fingerprint", "Frozen or not",
                   "Created at"]))
    s.append(rows(1.0 + half, ly + TITLE_H, half,
                  ["Compliance claim fingerprint", "Claim expiry", "Verdict required",
                   "Used counters", "Holder balances"]))
    s.append(f'<line x1="{1.0 + half}" y1="{ly + TITLE_H}" x2="{1.0 + half}" y2="{ly + lh}" '
             f'stroke="{RULE}" stroke-width="0.4"/>')

    # One straight arrow per claim down to the lot, both labelled "lot id".
    for ax, y0 in [(1.0 + cw / 2, top + TITLE_H + ROW_H * 5), (gx + 24, top + gh)]:
        s.append(f'<line x1="{ax}" y1="{y0}" x2="{ax}" y2="{ly}" stroke="{BLACK}" '
                 f'stroke-width="{SW}" marker-end="url(#head)"/>')
        s.append(label(ax + 3, (y0 + ly) / 2 + 2.5, "lot id"))
    s.append(label(W / 2, H - 2.5, "Lot record is on chain, claim fields are signed off chain",
                   anchor="middle"))
    s.append("</svg>")

    SVG.write_text("\n".join(s) + "\n", encoding="utf-8")
    converter = (
        "import cairosvg,sys;"
        "cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    )
    raw = PDF.with_suffix(".raw.pdf")
    subprocess.run(["/usr/bin/python3", "-c", converter, str(SVG), str(raw)], check=True)
    # Rewrite with Ghostscript (PDF 1.4) to drop the cairo transparency page group,
    # which triggers the pdfTeX warning about multiple page groups. Fonts stay embedded.
    subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=pdfwrite",
                    "-dCompatibilityLevel=1.4", "-dEmbedAllFonts=true",
                    "-dSubsetFonts=true", f"-sOutputFile={PDF}", str(raw)], check=True)
    raw.unlink()
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
