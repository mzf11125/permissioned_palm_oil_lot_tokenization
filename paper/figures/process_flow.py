#!/usr/bin/env python3
"""Palm oil process flow with token layer coverage (Fig. 2).

Uses the shared grayscale serif style from style.py (no hand-drawn icons).

Run:
  /usr/bin/python3 paper/figures/process_flow.py
"""

from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import style as S  # noqa: E402

SVG = HERE / "fig-process-flow.svg"
PDF = HERE / "fig-process-flow.pdf"
W = 516.0

# (number, title lines, detail lines, tag lines, outside the token?)
STEPS = [
    (1, ["Harvest", "fresh"], ["fruit bunches"], ["geospatial layer"], True),
    (2, ["Collection", "ramp"], ["aggregation"], ["geospatial layer"], True),
    (3, ["Mill", "extraction"], ["to crude palm oil"], ["geospatial layer"], True),
    (4, ["Mint a lot"], ["creates the token", "and its origin", "fingerprint"], ["on chain"], False),
    (5, ["Bulking and", "storage"], [], ["storage only,", "no token action"], False),
    (6, ["Transfer to a", "new holder"], [], ["needs a Pass", "verdict if flagged"], False),
    (7, ["Split into", "child lots"], [], ["needs a Pass", "verdict if flagged"], False),
    (8, ["Merge into", "a blend lot"], [], ["needs a Pass", "verdict if flagged"], False),
    (9, ["Freeze"], ["stop movement", "during an", "investigation"], ["on chain"], False),
    (10, ["Retire"], [], ["export or consume,", "needs Pass if flagged"], False),
]

BW, BH = 93.0, 68.0
GAP = (W - 2.0 - 5 * BW) / 4.0
X0 = 1.0


def block(
    lines: list[str],
    size: float,
    bold: bool,
    italic: bool,
    adv: float,
    y: float,
    cx: float,
    out: list[str],
) -> float:
    for ln in lines:
        out.append(S.text(cx, round(y, 2), ln, size, bold=bold, anchor="middle", italic=italic))
        y += adv
    return y


def step_card(x: float, y: float, step: tuple) -> list[str]:
    n, title, detail, tag, out = step
    fill = S.FILL_GRAY if out else S.FILL_WHITE
    dash = S.DASH_PATTERN if out else ""
    cx = x + BW / 2
    res = [S.rrect(x, y, BW, BH, fill, S.INK, S.STROKE_W, S.CORNER_R, dash)]

    # Step number badge in top-left corner.
    bx, by = x + 10.0, y + 9.5
    res.append(f'<circle cx="{bx}" cy="{by}" r="6.0" fill="{S.INK}"/>')
    res.append(S.text(bx, by + 2.8, str(n), 8.5, bold=True, anchor="middle", fill=S.FILL_WHITE))

    yy = y + 19.0
    blocks = [
        (title, S.TITLE_PT, True, False, 10.0),
        (detail, S.BODY_PT, False, False, 9.0),
        (tag, S.EDGE_PT, False, True, 8.8),
    ]
    first = True
    for lines, size, bold, italic, adv in blocks:
        if not lines:
            continue
        if not first:
            yy += 1.5
        yy = block(lines, size, bold, italic, adv, yy, cx, res)
        first = False
    return res


def main() -> None:
    top_y = 14.0
    bot_y = top_y + BH + 8.0
    py = bot_y + BH + 22.0
    ph = 36.0
    h = py + ph + 2.0

    s = S.svg_open(W, h)
    s.append(
        S.text(
            W / 2,
            11.0,
            "Palm oil process flow and token layer coverage",
            S.TITLE_PT,
            bold=True,
            anchor="middle",
        )
    )

    xs = [X0 + i * (BW + GAP) for i in range(5)]
    for i, x in enumerate(xs):
        s += step_card(x, top_y, STEPS[i])
        if i < 4:
            s.append(S.arrow(x + BW + 1.0, top_y + BH / 2, xs[i + 1] - 1.5, top_y + BH / 2))

    bxs = xs[::-1]
    mid5 = xs[4] + BW / 2
    s.append(S.arrow(mid5, top_y + BH + 1.0, mid5, bot_y - 1.5))

    for i, x in enumerate(bxs):
        s += step_card(x, bot_y, STEPS[5 + i])
        if i < 4:
            s.append(S.arrow(x - 1.0, bot_y + BH / 2, bxs[i + 1] + BW + 1.5, bot_y + BH / 2))

    # Verifier box in the geospatial layer, dashed arrow up into step 6.
    pw = 250.0
    px = W - 1.0 - pw
    pcx = px + pw / 2
    s.append(S.rrect(px, py, pw, ph, S.FILL_GRAY, S.INK, S.STROKE_W, S.CORNER_R, S.DASH_PATTERN))
    s.append(
        S.text(
            pcx,
            py + 11.0,
            "Geospatial layer: external verifier",
            S.TITLE_PT,
            bold=True,
            anchor="middle",
        )
    )
    s.append(
        S.text(
            pcx,
            py + 21.0,
            "checks the plots and signs a Pass or Fail verdict",
            S.BODY_PT,
            anchor="middle",
        )
    )
    s.append(
        S.text(
            pcx,
            py + 30.0,
            "Hansen GFC, JRC GFC2020, OSM, Descals 2024",
            S.EDGE_PT,
            anchor="middle",
            italic=True,
        )
    )
    # Dashed bus from verifier box up to all four gated steps: 6 (bxs[0]), 7 (bxs[1]), 8 (bxs[2]), 10 (bxs[4]).
    bus_y = bot_y + BH + 7.5
    s.append(S.hline(mid5, mid5, py, S.INK, 1.2, S.DASH_PATTERN))
    s.append(f'<line x1="{mid5}" y1="{py - 1.0}" x2="{mid5}" y2="{bus_y}" stroke="{S.INK}" stroke-width="1.2" stroke-dasharray="{S.DASH_PATTERN}"/>')
    target_xs = [bxs[i] + BW / 2 for i in (0, 1, 2, 4)]
    s.append(S.hline(min(target_xs), max(target_xs), bus_y, S.INK, 1.2, S.DASH_PATTERN))
    for tx in target_xs:
        s.append(S.arrow(tx, bus_y, tx, bot_y + BH + 1.5, S.DASH_PATTERN))
    s.append(
        S.text(
            pcx,
            bus_y + 10.5,
            "Pass verdict needed for steps 6, 7, 8, 10",
            S.EDGE_PT,
            anchor="middle",
            italic=True,
        )
    )

    # Legend, left of the verifier box.
    ly = py - 1.0
    s.append(S.rrect(1.0, ly, 16.0, 10.0, S.FILL_GRAY, S.INK, 1.2, 3.0, S.DASH_PATTERN))
    s.append(
        S.text(
            22.0,
            ly + 8.0,
            "geospatial layer: plots, harvest and mill, outside the token",
            S.BODY_PT,
        )
    )
    s.append(S.rrect(1.0, ly + 13.5, 16.0, 10.0, S.FILL_WHITE, S.INK, 1.2, 3.0))
    s.append(S.text(22.0, ly + 21.5, "recorded on the blockchain", S.BODY_PT))
    s.append(S.arrow(1.0, ly + 32.0, 20.0, ly + 32.0, S.DASH_PATTERN))
    s.append(
        S.text(
            25.0,
            ly + 35.0,
            "dashed arrow: signed verdict from external verifier",
            S.BODY_PT,
        )
    )

    s.append("</svg>")
    S.write_svg_and_pdf(SVG, PDF, s)


if __name__ == "__main__":
    main()
