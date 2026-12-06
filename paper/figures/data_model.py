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
W, H = 252.0, 170.0

BLACK = "black"
WHITE = "white"
ON_CHAIN = "#e6e6e6"
ROW_H = 11.0
TITLE_H = 15.0


def esc(value: str) -> str:
    return html.escape(value, quote=False)


def label(x: float, y: float, value: str, bold: bool = False,
          anchor: str = "start", size: float = 7.5) -> str:
    weight = ' font-weight="bold"' if bold else ""
    return (
        f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="Helvetica, Arial, sans-serif" '
        f'font-size="{size}"{weight} fill="{BLACK}">{esc(value)}</text>'
    )


def field(x: float, y: float, w: float, name: str, on_chain: bool = False) -> str:
    fill = ON_CHAIN if on_chain else WHITE
    return (
        f'<rect x="{x}" y="{y}" width="{w}" height="{ROW_H}" fill="{fill}" '
        f'stroke="{BLACK}" stroke-width="0.6"/>'
        + label(x + 3, y + 8.0, name)
    )


def association(points: list[tuple[float, float]]) -> str:
    """Draw an elbowed association whose last segment carries the arrowhead."""
    coords = " ".join(f"{x},{y}" for x, y in points)
    return (
        f'<polyline points="{coords}" fill="none" stroke="{BLACK}" '
        f'stroke-width="0.8" marker-end="url(#head)"/>'
    )


def class_box(x: float, y: float, w: float, title: str, fields: list[str],
              on_chain: bool = False, nested: tuple[float, list[str]] | None = None) -> tuple[str, float]:
    """Draw one class style compartment and return its SVG and height."""
    n_nested = 0
    nested_top = 0.0
    if nested is not None:
        nested_top, nested_fields = nested
        n_nested = len(nested_fields)
    h = TITLE_H + ROW_H * len(fields)
    if nested is not None:
        h = nested_top + TITLE_H + ROW_H * n_nested + 6
    box_fill = ON_CHAIN if on_chain else WHITE
    parts = [
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{box_fill}" '
        f'stroke="{BLACK}" stroke-width="0.8"/>',
        label(x + w / 2, y + 11, title, bold=True, anchor="middle"),
    ]
    for i, name in enumerate(fields):
        parts.append(field(x + 1, y + TITLE_H + i * ROW_H, w - 2, name, on_chain))
    if nested is not None:
        inner_y = y + nested_top
        inner_fields = nested[1]
        inner_h = TITLE_H + ROW_H * len(inner_fields)
        parts.append(
            f'<rect x="{x + 4}" y="{inner_y}" width="{w - 8}" height="{inner_h}" '
            f'fill="{WHITE}" stroke="{BLACK}" stroke-width="0.8"/>'
        )
        parts.append(label(x + w / 2, inner_y + 11, "PlotCommitment",
                           bold=True, anchor="middle"))
        for i, name in enumerate(inner_fields):
            parts.append(field(x + 5, inner_y + TITLE_H + i * ROW_H, w - 10, name))
    return "".join(parts), h


def main() -> None:
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
        f'viewBox="0 0 {W} {H}">',
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="4" markerHeight="4" orient="auto">'
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="{BLACK}"/></marker></defs>',
        label(W / 2, 10, "Solidity lot and claim structures", bold=True, anchor="middle", size=8),
    ]

    left_x, center_x, right_x = 1.0, 77.0, 171.0
    left_w, center_w, right_w = 68.0, 86.0, 80.0
    top = 20.0

    left_svg, left_h = class_box(
        left_x, top, left_w, "ComplianceClaim",
        ["lotId", "claimType", "value", "validUntil", "nonce"],
    )
    center_svg, center_h = class_box(
        center_x, top, center_w, "Lot",
        [
            "lotId", "mass", "originHash", "isFrozen", "createdAt",
            "complianceClaimHash", "claimExpiry", "claimRequired",
            "gate: claimNonces", "ledger: holder, balance",
        ],
        on_chain=True,
    )
    right_svg, _ = class_box(
        right_x, top, right_w, "GeospatialClaim",
        ["lotId", "verdict", "rulesetEpoch", "validUntil", "nonce"],
        nested=(72.0, ["plotId", "category", "scaledCoordinates", "commitment"]),
    )
    s.extend([left_svg, center_svg, right_svg])

    # Both signed claims feed the on chain lot record through the clear gaps.
    s.append(association([(left_x + left_w, top + 20),
                          (left_x + left_w + 4, top + 20),
                          (left_x + left_w + 4, top + 66),
                          (center_x, top + 66)]))
    s.append(association([(right_x, top + 99),
                          (right_x - 4, top + 99),
                          (right_x - 4, top + 60),
                          (center_x + center_w, top + 60)]))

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
