#!/usr/bin/env python3
"""Two layer signed claim flow (Fig. 4, one IEEE column, 252 pt).

Top band: external geospatial layer (light gray dashed).
Bottom band: token layer of this paper (white solid).
Uses the shared grayscale serif style from style.py (no hand-drawn icons).

Run:
  /usr/bin/python3 paper/figures/claim_flow.py
"""

from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import style as S  # noqa: E402

SVG = HERE / "fig-claim-flow.svg"
PDF = HERE / "fig-claim-flow.pdf"
W = 252.0


def badge(x: float, y: float, n: int) -> str:
    return (
        f'<circle cx="{x}" cy="{y}" r="6.0" fill="{S.INK}"/>'
        + S.text(x, y + 2.8, str(n), 8.5, bold=True, anchor="middle", fill=S.FILL_WHITE)
    )


def main() -> None:
    top_h = 58.0
    by = 1.0 + top_h + 8.0
    top2 = by + 23.0
    bot_h = 134.0
    h = top2 + bot_h + 1.0

    s = S.svg_open(W, h)

    # ---------------- top band: geospatial layer (external)
    s.append(S.rrect(1.0, 1.0, W - 2.0, top_h, S.FILL_GRAY, S.INK, S.STROKE_W, S.CORNER_R, S.DASH_PATTERN))
    s.append(
        S.text(
            8.0,
            14.5,
            "Geospatial layer (external verifier: Hansen & JRC)",
            S.TITLE_PT,
            bold=True,
        )
    )

    # Three plain white rounded boxes in top band
    bw1, bh1 = 68.0, 36.0
    bw2, bh2 = 54.0, 36.0
    bw3, bh3 = 72.0, 36.0
    y_box = 19.5
    x1 = 8.0
    x2 = x1 + bw1 + 20.0
    x3 = x2 + bw2 + 22.0

    s.append(S.rrect(x1, y_box, bw1, bh1, S.FILL_WHITE, S.INK, 1.2, 4.0))
    s.append(S.text(x1 + bw1 / 2, y_box + 14.5, "Satellite &", S.BODY_PT, anchor="middle"))
    s.append(S.text(x1 + bw1 / 2, y_box + 26.5, "oil palm plots", S.BODY_PT, anchor="middle"))

    s.append(S.arrow(x1 + bw1 + 1.0, y_box + bh1 / 2, x2 - 1.5, y_box + bh1 / 2))

    s.append(S.rrect(x2, y_box, bw2, bh2, S.FILL_WHITE, S.INK, 1.2, 4.0))
    s.append(S.text(x2 + bw2 / 2, y_box + 21.0, "Verifier", S.BODY_PT, bold=True, anchor="middle"))

    s.append(S.arrow(x2 + bw2 + 1.0, y_box + bh2 / 2, x3 - 1.5, y_box + bh2 / 2))

    s.append(S.rrect(x3, y_box, bw3, bh3, S.FILL_WHITE, S.INK, 1.2, 4.0))
    s.append(S.text(x3 + bw3 / 2, y_box + 14.5, "Signed verdict:", S.BODY_PT, anchor="middle"))
    s.append(S.text(x3 + bw3 / 2, y_box + 26.5, "Pass", S.TITLE_PT, bold=True, anchor="middle"))

    # ---------------- boundary and signed claim crossing it
    s.append(S.hline(1.0, W - 1.0, by, S.INK, 1.0, S.DASH_PATTERN))
    s.append(S.arrow(24.0, 1.0 + top_h, 24.0, top2 - 1.5, S.DASH_PATTERN))
    s.append(
        S.text(
            34.0,
            by + 11.0,
            "signed claim: lot id, plot hash, verdict,",
            S.EDGE_PT,
            italic=True,
        )
    )
    s.append(
        S.text(
            34.0,
            by + 21.0,
            "rule version, expiry, one-time counter",
            S.EDGE_PT,
            italic=True,
        )
    )

    # ---------------- bottom band: token layer (on chain)
    s.append(S.rrect(1.0, top2, W - 2.0, bot_h, S.FILL_WHITE, S.INK, S.STROKE_W, S.CORNER_R))
    s.append(S.text(8.0, top2 + 14.5, "Token layer (this paper, on chain)", S.TITLE_PT, bold=True))

    # Step 1
    ya = top2 + 27.5
    s.append(badge(13.0, ya, 1))
    s.append(S.rrect(24.0, ya - 11.0, 28.0, 22.0, S.FILL_GRAY, S.INK, 1.1, 3.0, S.DASH_PATTERN))
    s.append(S.text(38.0, ya + 3.0, "Plot", S.BODY_PT, anchor="middle"))
    s.append(S.arrow(53.0, ya, 65.0, ya))
    s.append(S.rrect(66.0, ya - 11.0, 30.0, 22.0, S.FILL_WHITE, S.INK, 1.1, 3.0))
    s.append(S.text(81.0, ya + 3.0, "Hash", S.BODY_PT, bold=True, anchor="middle"))
    s.append(S.text(102.0, ya - 2.0, "Agent binds plot hash to lot,", S.BODY_PT))
    s.append(S.text(102.0, ya + 9.0, "no map coordinates stored on chain", S.BODY_PT))

    # Step 2
    yb = ya + 29.0
    s.append(badge(13.0, yb, 2))
    s.append(S.rrect(24.0, yb - 12.0, 72.0, 24.0, S.FILL_WHITE, S.INK, 1.1, 3.0))
    s.append(S.text(60.0, yb + 3.0, "Contract checks", S.BODY_PT, bold=True, anchor="middle"))
    s.append(S.text(102.0, yb - 2.0, "Signature, lot, plot binding, verdict,", S.BODY_PT))
    s.append(S.text(102.0, yb + 9.0, "rule version, expiry, one-time counter", S.BODY_PT))

    # Step 3 & 4
    yc = yb + 42.0
    s.append(badge(13.0, yc, 3))
    s.append(S.rrect(24.0, yc - 14.0, 56.0, 28.0, S.FILL_GRAY, S.INK, 1.2, 4.0))
    s.append(S.text(52.0, yc + 3.0, "Claim gate", S.BODY_PT, bold=True, anchor="middle"))

    s.append(S.arrow(81.0, yc, 104.0, yc))
    s.append(S.text(92.5, yc - 5.0, "Pass", S.EDGE_PT, anchor="middle", italic=True))

    s.append(badge(124.0, yc - 20.0, 4))
    op_w, op_h = 31.5, 26.0
    for idx, lab in enumerate(["transfer", "split", "merge", "retire"]):
        ox = 107.0 + idx * (op_w + 4.0)
        s.append(S.rrect(ox, yc - 13.0, op_w, op_h, S.FILL_WHITE, S.INK, 1.2, 4.0))
        s.append(S.text(ox + op_w / 2, yc + 3.0, lab, S.BODY_PT, anchor="middle"))

    s.append(
        S.text(
            W / 2,
            top2 + bot_h - 8.0,
            "Coordinates are never stored on chain",
            S.EDGE_PT,
            anchor="middle",
            italic=True,
        )
    )

    s.append("</svg>")
    S.write_svg_and_pdf(SVG, PDF, s)


if __name__ == "__main__":
    main()
