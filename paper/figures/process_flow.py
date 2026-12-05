#!/usr/bin/env python3
"""Render a numbered palm oil process flow and mark token layer coverage.

Pure Python SVG generation. Conversion uses cairosvg from /usr/bin/python3, which
is already installed. No new packages are required.

Run:
  /usr/bin/python3 paper/figures/process_flow.py
"""

from pathlib import Path
import html
import subprocess

HERE = Path(__file__).resolve().parent
SVG = HERE / "fig-process-flow.svg"
PDF = HERE / "fig-process-flow.pdf"
W, H = 504.0, 258.0

OUTSIDE = "white"
TRACKED = "#e6e6e6"
PRIOR = "#cccccc"
BLACK = "black"
GRAY = "gray25"


def esc(text: str) -> str:
    return html.escape(text, quote=False)


def text(x: float, y: float, value: str, size: float = 8, bold: bool = False,
         anchor: str = "start", fill: str = BLACK) -> str:
    weight = ' font-weight="bold"' if bold else ""
    return (
        f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="Helvetica" '
        f'font-size="{size}"{weight} fill="{fill}">{esc(value)}</text>'
    )


def rect(x: float, y: float, w: float, h: float, fill: str = OUTSIDE,
         stroke: str = BLACK, dash: str = "") -> str:
    dash_attr = f' stroke-dasharray="{dash}"' if dash else ""
    return (
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="2" fill="{fill}" '
        f'stroke="{stroke}" stroke-width="0.8"{dash_attr}/>'
    )


def arrow(x1: float, y1: float, x2: float, y2: float, dash: str = "") -> str:
    dash_attr = f' stroke-dasharray="{dash}"' if dash else ""
    return (
        f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{GRAY}" '
        f'stroke-width="0.8"{dash_attr} marker-end="url(#head)"/>'
    )


STEPS = [
    (1, "Harvest fresh", "fruit bunches", "outside"),
    (2, "Collection ramp", "aggregation", "outside"),
    (3, "Mill extraction", "to crude palm oil", "outside"),
    (4, "Lot mint", "with origin hash", "on chain"),
    (5, "Bulking and", "storage", "lot state"),
    (6, "Custody transfer", "with claim gate", "on chain"),
    (7, "Split into", "child lots", "on chain"),
    (8, "Merge into", "certified blend", "on chain"),
    (9, "Administrative", "freeze and hold", "on chain"),
    (10, "Retire or", "export", "retire on chain"),
]


def main() -> None:
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
        f'viewBox="0 0 {W} {H}">',
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5" markerHeight="5" orient="auto">'
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="{GRAY}"/></marker></defs>',
        text(W / 2, 14, "Palm oil process flow and token layer coverage", 9, True, "middle"),
    ]

    # Top row steps 1 to 5, left to right.
    top_y = 28
    xs = [4, 104, 204, 304, 404]
    for i, x in enumerate(xs):
        number, line1, line2, tag = STEPS[i]
        fill = OUTSIDE if tag == "outside" else TRACKED
        s.append(rect(x, top_y, 92, 58, fill))
        s.append(text(x + 4, top_y + 13, f"{number}. {line1}", 8, True))
        s.append(text(x + 4, top_y + 25, line2, 8))
        s.append(text(x + 4, top_y + 43, tag, 7, fill=GRAY))
        if i < 4:
            s.append(arrow(x + 92, top_y + 29, xs[i + 1], top_y + 29))

    # Wrap from step 5 down to step 6, then steps 6 to 10 right to left.
    bottom_y = 118
    bottom_xs = [404, 304, 204, 104, 4]
    s.append(arrow(450, top_y + 58, 450, bottom_y))
    for i, x in enumerate(bottom_xs):
        number, line1, line2, tag = STEPS[5 + i]
        fill = OUTSIDE if tag == "outside" else TRACKED
        s.append(rect(x, bottom_y, 92, 58, fill))
        s.append(text(x + 4, bottom_y + 13, f"{number}. {line1}", 8, True))
        s.append(text(x + 4, bottom_y + 25, line2, 8))
        s.append(text(x + 4, bottom_y + 43, tag, 7, fill=GRAY))
        if i < 4:
            s.append(arrow(x, bottom_y + 29, bottom_xs[i + 1] + 92, bottom_y + 29))

    # Prior geospatial layer supplies the signed verdict consumed at the claim gate.
    s.append(rect(368, 198, 128, 28, PRIOR, BLACK, "3 2"))
    s.append(text(374, 209, "Prior geospatial layer", 7.5, True))
    s.append(text(374, 220, "signed EUDR verdict", 7.5))
    s.append(arrow(432, 198, 450, 176, "4 2"))

    # Legend placed below the prior layer box so nothing overlaps.
    s.append(rect(4, 236, 12, 10, OUTSIDE))
    s.append(text(20, 244, "outside token tracking", 7.5))
    s.append(rect(164, 236, 12, 10, TRACKED))
    s.append(text(180, 244, "tracked on chain", 7.5))
    s.append(arrow(300, 241, 316, 241, "4 2"))
    s.append(text(320, 244, "prior signed verdict", 7.5))

    s.append("</svg>")
    SVG.write_text("\n".join(s) + "\n", encoding="utf-8")

    converter = (
        "import cairosvg,sys;"
        "cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    )
    subprocess.run(["/usr/bin/python3", "-c", converter, str(SVG), str(PDF)], check=True)
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
