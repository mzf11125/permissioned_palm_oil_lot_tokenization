#!/usr/bin/env python3
"""Render the lot and claim records as a compact diagram (Fig. 3, 252 pt).

Uses the shared grayscale serif style from style.py: white solid boxes for
on-chain state, light gray dashed boxes for signed off-chain claims.

Run:
  /usr/bin/python3 paper/figures/data_model.py
"""

from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import style as S  # noqa: E402

SVG = HERE / "fig-data-model.svg"
PDF = HERE / "fig-data-model.pdf"

W = 252.0
ROW_H = 10.2
TITLE_H = 13.5


def rows(
    x: float,
    y: float,
    w: float,
    names: list[str],
    bold_indices: set[int] | None = None,
    rule_color: str = S.INK,
    skip_rule_indices: set[int] | None = None,
) -> str:
    bold_indices = bold_indices or set()
    skip_rule_indices = skip_rule_indices or set()
    out = []
    for i, name in enumerate(names):
        ry = y + i * ROW_H
        if i > 0 and i not in skip_rule_indices:
            out.append(S.hline(x + 3.0, x + w - 3.0, ry, rule_color, 0.5))
        out.append(S.text(x + 4.5, ry + 7.8, name, S.BODY_PT, bold=(i in bold_indices)))
    return "".join(out)


def main() -> None:
    top = 1.0
    cw = 84.0
    gap = 6.0
    gx = 1.0 + cw + gap
    gw = W - 1.0 - gx
    colw = 70.0

    inner = [
        "Plot identifier",
        "Category",
        "Coordinates",
        "Only 32 byte",
        "hash is signed",
    ]
    inner_h = 13.0 + ROW_H * len(inner) + 1.5
    gh = TITLE_H + 11.0 + inner_h + 3.0

    ly = top + gh + 11.0
    lh = TITLE_H + ROW_H * 4 + 1.5

    ay = ly + lh + 3.5
    ah = 13.5 + ROW_H + 2.5

    gy = ay + ah + 4.5
    h = gy + 11.0

    s = S.svg_open(W, h)

    # Compliance claim (left), signed off chain.
    cf = ["Lot identifier", "Claim type", "Value", "Expiry", "One time counter"]
    s.append(S.rrect(1.0, top, cw, gh, S.FILL_GRAY, S.INK, S.STROKE_W, S.CORNER_R, S.DASH_PATTERN))
    s.append(S.text(1.0 + cw / 2, top + 11.5, "Compliance claim", S.TITLE_PT, bold=True, anchor="middle"))
    s.append(S.hline(3.0, 1.0 + cw - 3.0, top + TITLE_H, S.INK, 0.75))
    s.append(rows(1.0, top + TITLE_H, cw, cf))

    # Geospatial claim (right) with built-off-chain plot inputs inside.
    gf = ["Lot identifier", "Verdict", "Rule version", "Expiry", "One time counter"]
    s.append(S.rrect(gx, top, gw, gh, S.FILL_GRAY, S.INK, S.STROKE_W, S.CORNER_R, S.DASH_PATTERN))
    s.append(S.text(gx + gw / 2, top + 11.5, "Geospatial claim", S.TITLE_PT, bold=True, anchor="middle"))
    s.append(S.hline(gx + 2.0, gx + gw - 2.0, top + TITLE_H, S.INK, 0.75))
    s.append(rows(gx, top + TITLE_H, colw, gf))

    nx = gx + colw + 3.0
    nw = gx + gw - 4.0 - nx
    cap_y = top + TITLE_H
    dx, dy = nx + 4.0, cap_y + 6.5
    s.append(
        f'<path d="M {dx - 3.5} {dy} L {dx} {dy - 2.5} L {dx + 3.5} {dy} L {dx} {dy + 2.5} z" '
        f'fill="{S.INK}"/>'
    )
    s.append(S.text(dx + 6.0, cap_y + 9.2, "includes", S.EDGE_PT, italic=True))

    by = cap_y + 11.5
    s.append(S.rrect(nx, by, nw, inner_h, S.FILL_WHITE, S.INK, 1.1, 4.0, S.DASH_PATTERN))
    s.append(S.text(nx + nw / 2, by + 10.0, "Built off chain", S.BODY_PT, bold=True, anchor="middle"))
    s.append(S.hline(nx + 2.0, nx + nw - 2.0, by + 13.5, S.INK, 0.6))
    s.append(
        rows(
            nx,
            by + 13.5,
            nw,
            inner,
            bold_indices={3, 4},
            skip_rule_indices={4},
        )
    )

    # Lot record, on chain.
    left = ["Lot identifier", "Mass (kg)", "Origin fingerprint", "Frozen or not"]
    right = ["Created at", "Compliance claim fingerprint", "Claim expiry", "Verdict required"]
    s.append(S.rrect(1.0, ly, W - 2.0, lh, S.FILL_WHITE, S.INK, S.STROKE_W, S.CORNER_R))
    s.append(S.text(W / 2, ly + 11.5, "Lot record", S.TITLE_PT, bold=True, anchor="middle"))
    s.append(S.hline(3.0, W - 3.0, ly + TITLE_H, S.INK, 0.75))
    half = (W - 2.0) / 2.0
    s.append(rows(1.0, ly + TITLE_H, half, left))
    s.append(rows(1.0 + half, ly + TITLE_H, half, right))
    s.append(S.vline(1.0 + half, ly + TITLE_H + 2.0, ly + lh - 2.0, S.INK, 0.6))

    # Kept alongside the lot record (not inside it).
    s.append(S.rrect(1.0, ay, W - 2.0, ah, S.FILL_WHITE, S.INK, S.STROKE_W, S.CORNER_R, S.DASH_PATTERN))
    s.append(
        S.text(
            W / 2,
            ay + 11.0,
            "Kept alongside the lot record, not inside it",
            S.BODY_PT,
            anchor="middle",
            italic=True,
        )
    )
    s.append(S.hline(3.0, W - 3.0, ay + 13.5, S.INK, 0.6))
    s.append(S.text(5.5, ay + 13.5 + 8.0, "Nonces, balances", S.BODY_PT))
    s.append(S.text(1.0 + half + 4.5, ay + 13.5 + 8.0, "Geospatial state & plot", S.BODY_PT))
    s.append(S.vline(1.0 + half, ay + 15.5, ay + ah - 2.0, S.INK, 0.6))

    # One straight arrow per claim down to the lot, both labelled "lot id".
    for ax, y0 in [(1.0 + cw / 2, top + gh), (gx + 32.0, top + gh)]:
        s.append(S.arrow(ax, y0 + 0.5, ax, ly - 1.5))
        s.append(S.text(ax + 4.0, (y0 + ly) / 2 + 2.5, "lot id", S.EDGE_PT, italic=True))

    # Legend.
    s.append(S.rrect(1.0, gy, 12.0, 9.0, S.FILL_WHITE, S.INK, 1.2, 2.5))
    s.append(S.text(16.0, gy + 7.5, "on chain", S.BODY_PT))
    s.append(S.rrect(60.0, gy, 12.0, 9.0, S.FILL_GRAY, S.INK, 1.2, 2.5, S.DASH_PATTERN))
    s.append(S.text(75.0, gy + 7.5, "signed off chain", S.BODY_PT))
    s.append(S.rrect(144.0, gy, 12.0, 9.0, S.FILL_WHITE, S.INK, 1.2, 2.5, S.DASH_PATTERN))
    s.append(S.text(159.0, gy + 7.5, "alongside record", S.BODY_PT))

    s.append("</svg>")
    S.write_svg_and_pdf(SVG, PDF, s)


if __name__ == "__main__":
    main()
