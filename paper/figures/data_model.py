#!/usr/bin/env python3
"""Render the Solidity lot and claim structures as a compact class style diagram.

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
W, H = 252.0, 176.0

BLACK = "black"
WHITE = "white"
ON_CHAIN = "#e6e6e6"
RULE = "#8c8c8c"
ROW_H = 11.0
TITLE_H = 15.0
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
        out.append(label(x + 3, ry + 8.0, name))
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
            + label(x + w / 2, y + 10.5, title, bold=True, anchor="middle")
            + hline(x, x + w, y + TITLE_H, BLACK, SW)
            + rows(x, y + TITLE_H, w, fields))


def geo_box(x: float, y: float, w: float, title: str, fields: list[str],
            inner_title: str, inner_fields: list[str]) -> str:
    pad = 4.0
    parts = [simple_box(x, y, w, title, fields)]
    cap_y = y + TITLE_H + ROW_H * len(fields)
    # Composition marker (filled diamond) and caption above the nested box.
    dx, dy = x + pad + 3.5, cap_y + 5.5
    parts.append(f'<path d="M {dx-3.5} {dy} L {dx} {dy-2.5} L {dx+3.5} {dy} L {dx} {dy+2.5} z" '
                 f'fill="{BLACK}"/>')
    parts.append(label(dx + 6, cap_y + 8, "nested", italic=True))
    iy = cap_y + 10.5
    ih = TITLE_H + ROW_H * len(inner_fields)
    parts.append(hline(x, x + w, cap_y, BLACK, SW))
    parts.append(frame(x + pad, iy, w - 2 * pad, ih, WHITE))
    parts.append(label(x + w / 2, iy + 10.5, inner_title, bold=True, anchor="middle"))
    parts.append(hline(x + pad, x + w - pad, iy + TITLE_H, BLACK, SW))
    parts.append(rows(x + pad, iy + TITLE_H, w - 2 * pad, inner_fields))
    total = (iy + ih + pad) - y
    # Redraw the outer frame as an unfilled outline sized to include the nested box.
    parts.insert(0, frame(x, y, w, total, WHITE))
    return "".join(parts), total


def main() -> None:
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
        f'viewBox="0 0 {W} {H}">',
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5" markerHeight="5" orient="auto">'
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="{BLACK}"/></marker></defs>',
        label(W / 2, 10, "Solidity lot and claim structures", bold=True, anchor="middle", size=8),
    ]

    top = 18.0
    left_x, left_w = 1.0, 64.0
    center_w, right_w = 77.0, 72.0
    gap = (W - 2.0 - left_w - center_w - right_w) / 2
    center_x = left_x + left_w + gap
    right_x = center_x + center_w + gap

    s.append(simple_box(left_x, top, left_w, "ComplianceClaim",
                        ["lotId", "claimType", "value", "validUntil", "nonce"]))
    s.append(simple_box(center_x, top, center_w, "Lot", [
        "lotId", "mass", "originHash", "isFrozen", "createdAt",
        "complianceClaimHash", "claimExpiry", "claimRequired",
        "gate: claimNonces", "ledger: holder, balance",
    ], on_chain=True))
    geo_svg, geo_h = geo_box(
        right_x, top, right_w, "GeospatialClaim",
        ["lotId", "verdict", "rulesetEpoch", "validUntil", "nonce"],
        "PlotCommitment", ["plotId", "category", "scaledCoordinates", "commitment"])
    s.append(geo_svg)

    # One straight arrow per claim, from its lotId row to the lotId row of Lot.
    ay = top + TITLE_H + ROW_H / 2
    s.append(arrow(left_x + left_w, center_x, ay, "lotId"))
    s.append(arrow(right_x, center_x + center_w, ay, "lotId"))

    s.append(label(W / 2, H - 3,
                   "Lot is on chain, claim fields are signed off chain",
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
