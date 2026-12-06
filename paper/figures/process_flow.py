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
W, H = 516.0, 198.0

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

BW, BH = 94.0, 52.0          # box size in pt (figure is drawn at its printed width)
GAP = (W - 1.0 - 5 * BW) / 4  # equal gaps between the five boxes
X0 = 0.5


def step_box(x: float, y: float, step) -> list:
    number, line1, line2, tag = step
    fill = OUTSIDE if tag == "outside" else TRACKED
    return [
        rect(x, y, BW, BH, fill),
        text(x + 5, y + 14, f"{number}. {line1}", 8.5, True),
        text(x + 5, y + 26, line2, 8),
        text(x + 5, y + 42, tag, 7.5, fill=GRAY),
    ]


def main() -> None:
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
        f'viewBox="0 0 {W} {H}">',
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5" markerHeight="5" orient="auto">'
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="{GRAY}"/></marker></defs>',
        text(W / 2, 10, "Palm oil process flow and token layer coverage", 9.5, True, "middle"),
    ]

    # Top row steps 1 to 5, left to right.
    top_y = 19.0
    xs = [X0 + i * (BW + GAP) for i in range(5)]
    for i, x in enumerate(xs):
        s += step_box(x, top_y, STEPS[i])
        if i < 4:
            s.append(arrow(x + BW, top_y + BH / 2, xs[i + 1], top_y + BH / 2))

    # Wrap from step 5 down to step 6, then steps 6 to 10 right to left.
    bottom_y = 97.0
    bottom_xs = xs[::-1]
    mid5 = xs[4] + BW / 2
    s.append(arrow(mid5, top_y + BH, mid5, bottom_y))
    for i, x in enumerate(bottom_xs):
        s += step_box(x, bottom_y, STEPS[5 + i])
        if i < 4:
            s.append(arrow(x, bottom_y + BH / 2, bottom_xs[i + 1] + BW, bottom_y + BH / 2))

    # Prior geospatial layer supplies the signed verdict consumed at the claim gate.
    px, py, pw, ph = W - 0.5 - 132, 168.0, 132.0, 29.0
    s.append(rect(px, py, pw, ph, PRIOR, BLACK, "3 2"))
    s.append(text(px + 6, py + 12, "Prior geospatial layer", 8, True))
    s.append(text(px + 6, py + 23, "signed EUDR verdict", 8))
    s.append(arrow(mid5, py, mid5, bottom_y + BH, "4 2"))

    # Legend sits level with the prior layer box, left of it.
    ly = 177.0
    s.append(rect(0.5, ly, 12, 10, OUTSIDE))
    s.append(text(18, ly + 8, "outside token tracking", 8))
    s.append(rect(128, ly, 12, 10, TRACKED))
    s.append(text(146, ly + 8, "tracked on chain", 8))
    s.append(arrow(240, ly + 5, 258, ly + 5, "4 2"))
    s.append(text(264, ly + 8, "prior signed verdict", 8))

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
