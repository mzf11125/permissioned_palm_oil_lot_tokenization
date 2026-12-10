#!/usr/bin/env python3
"""Palm oil process flow and token lifecycle (Fig. 2, full text width 516 pt).

Two lanes plus exception state and external geospatial verifier:
  - Lane A: Physical supply chain (off chain, grey solid boxes)
  - Lane B: Token lifecycle (on chain, white solid boxes)
  - Freeze: Side exception state below Lane B
  - External geospatial verifier: Grey dashed box with one dashed arrow to Lane B gate

Uses the shared grayscale serif style from style.py (no hyphens, dashes, or semicolons).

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


def card(
    x: float,
    y: float,
    w: float,
    h: float,
    title: str,
    lines: list[str],
    fill: str,
    dash: str = "",
    sw: float = S.STROKE_W,
) -> list[str]:
    cx = x + w / 2
    res = [S.rrect(x, y, w, h, fill, S.INK, sw, S.CORNER_R, dash)]
    res.append(S.text(cx, y + 13.5, title, S.TITLE_PT, bold=True, anchor="middle"))
    yy = y + 24.5
    for ln in lines:
        res.append(S.text(cx, yy, ln, S.BODY_PT, anchor="middle", italic=True))
        yy += 10.0
    return res


def main() -> None:
    s = S.svg_open(W, 270.0)

    # Figure title
    s.append(
        S.text(
            W / 2,
            11.0,
            "Palm oil process flow and token lifecycle",
            S.TITLE_PT,
            bold=True,
            anchor="middle",
        )
    )

    # ---------------- Lane A: Physical supply chain (off chain)
    s.append(S.text(4.0, 23.0, "Lane A: Physical supply chain (off chain)", S.BODY_PT, bold=True))
    ay = 28.0
    aw, ah, agap = 110.0, 38.0, 24.0
    lane_a = [
        ("Harvest FFB", ["fresh fruit bunches"]),
        ("Collection ramp", ["aggregation"]),
        ("Mill to CPO", ["crude palm oil"]),
        ("Bulking and storage", ["off chain, no token action"]),
    ]
    axs = [2.0 + i * (aw + agap) for i in range(4)]
    for i, (title, lines) in enumerate(lane_a):
        s += card(axs[i], ay, aw, ah, title, lines, S.FILL_GRAY, sw=1.2)
        if i < 3:
            s.append(S.arrow(axs[i] + aw + 1.0, ay + ah / 2, axs[i + 1] - 1.5, ay + ah / 2))

    # ---------------- Lane B: Token lifecycle (on chain)
    s.append(S.text(62.0, 86.0, "Lane B: Token lifecycle (on chain)", S.BODY_PT, bold=True))
    by = 92.0
    bw, bh, bgap = 88.0, 44.0, 18.0
    lane_b = [
        ("Mint lot", ["origin hash,", "plot bound"]),
        ("Transfer", ["flagged lot", "needs Pass"]),
        ("Split", ["flagged lot", "needs Pass"]),
        ("Merge", ["flagged lot", "needs Pass"]),
        ("Retire", ["export or consume,", "needs Pass"]),
    ]
    bxs = [2.0 + i * (bw + bgap) for i in range(5)]
    for i, (title, lines) in enumerate(lane_b):
        s += card(bxs[i], by, bw, bh, title, lines, S.FILL_WHITE)
        if i < 4:
            s.append(S.arrow(bxs[i] + bw + 1.0, by + bh / 2, bxs[i + 1] - 1.5, by + bh / 2))

    # Arrow from Lane A Mill to CPO (axs[2]) down into Lane B Mint lot (bxs[0])
    mill_cx = axs[2] + aw / 2
    mint_cx = bxs[0] + bw / 2
    elbow_y = ay + ah + 7.0
    s.append(f'<line x1="{mill_cx}" y1="{ay + ah + 0.5}" x2="{mill_cx}" y2="{elbow_y}" stroke="{S.INK}" stroke-width="1.2"/>')
    s.append(S.hline(mint_cx, mill_cx, elbow_y, S.INK, 1.2))
    s.append(S.arrow(mint_cx, elbow_y, mint_cx, by - 1.5))

    # ---------------- Gate rule banner under Transfer, Split, Merge, Retire
    gy = by + bh + 6.0
    gx = bxs[1]
    gw = bxs[4] + bw - gx
    gh = 24.0
    s.append(S.rrect(gx, gy, gw, gh, S.FILL_WHITE, S.INK, 1.0, 3.0))
    gcx = gx + gw / 2
    s.append(
        S.text(
            gcx,
            gy + 10.0,
            "Flagged lot: Transfer, Split, Merge and Retire need an unexpired Pass.",
            S.EDGE_PT,
            bold=True,
            anchor="middle",
        )
    )
    s.append(
        S.text(
            gcx,
            gy + 20.0,
            "Fail freezes the lot. Review is not accepted on chain.",
            S.EDGE_PT,
            anchor="middle",
            italic=True,
        )
    )
    # Short vertical ticks linking gate banner up to the 4 gated boxes
    for idx in (1, 2, 3, 4):
        tx = bxs[idx] + bw / 2
        s.append(S.vline(tx, by + bh + 0.5, gy - 0.5, S.INK, 0.9))

    # ---------------- Bottom row: Freeze side state (left) & External verifier (right)
    ry = gy + gh + 16.0
    rh = 48.0

    # Freeze side state box
    fw = 196.0
    fx = 2.0
    fcx = fx + fw / 2
    s.append(S.rrect(fx, ry, fw, rh, S.FILL_WHITE, S.INK, S.STROKE_W, S.CORNER_R))
    s.append(S.text(fcx, ry + 13.0, "Freeze (exception state)", S.TITLE_PT, bold=True, anchor="middle"))
    s.append(S.text(fcx, ry + 24.5, "Investigation or stored Fail verdict,", S.BODY_PT, anchor="middle"))
    s.append(S.text(fcx, ry + 35.0, "blocks Transfer, Split, Merge and Retire", S.BODY_PT, anchor="middle"))
    # Link Freeze box up to the gated operations banner
    freeze_link_x = gx + 36.0
    s.append(S.hline(fcx, freeze_link_x, ry - 7.0, S.INK, 1.1))
    s.append(f'<line x1="{fcx}" y1="{ry - 0.5}" x2="{fcx}" y2="{ry - 7.0}" stroke="{S.INK}" stroke-width="1.1"/>')
    s.append(S.arrow(freeze_link_x, ry - 7.0, freeze_link_x, gy + gh + 1.5))
    s.append(S.text(fcx - 4.0, ry - 9.0, "blocks", S.EDGE_PT, anchor="end", italic=True))

    # External geospatial verifier box
    vx = 212.0
    vw = W - 2.0 - vx
    vcx = vx + vw / 2
    s.append(S.rrect(vx, ry, vw, rh, S.FILL_GRAY, S.INK, S.STROKE_W, S.CORNER_R, S.DASH_PATTERN))
    s.append(
        S.text(
            vcx,
            ry + 13.0,
            "External geospatial verifier (outside this paper)",
            S.TITLE_PT,
            bold=True,
            anchor="middle",
        )
    )
    s.append(
        S.text(
            vcx,
            ry + 24.5,
            "Checks plots: Hansen GFC, JRC GFC2020, OSM, Descals 2024",
            S.BODY_PT,
            anchor="middle",
        )
    )
    s.append(
        S.text(
            vcx,
            ry + 35.5,
            "Issues Pass, Review or Fail. Signed Pass or Fail goes on chain",
            S.BODY_PT,
            anchor="middle",
            italic=True,
        )
    )
    # Wait: no semicolon in labels! Replace semicolon in line above!

    # One clean dashed arrow from verifier box up to the gate banner
    s.append(S.arrow(vcx, ry - 0.5, vcx, gy + gh + 1.5, S.DASH_PATTERN))
    s.append(S.text(vcx + 5.0, ry - 5.0, "signed Pass or Fail claim", S.EDGE_PT, italic=True))

    # ---------------- Legend (single bottom row)
    ly = ry + rh + 10.0
    s.append(S.rrect(2.0, ly, 12.0, 9.0, S.FILL_WHITE, S.INK, 1.2, 2.5))
    s.append(S.text(18.0, ly + 7.5, "on chain", S.BODY_PT))

    s.append(S.rrect(74.0, ly, 12.0, 9.0, S.FILL_GRAY, S.INK, 1.2, 2.5))
    s.append(S.text(90.0, ly + 7.5, "off chain physical", S.BODY_PT))

    s.append(S.rrect(176.0, ly, 12.0, 9.0, S.FILL_GRAY, S.INK, 1.2, 2.5, S.DASH_PATTERN))
    s.append(S.text(192.0, ly + 7.5, "external verifier", S.BODY_PT))

    s.append(S.arrow(276.0, ly + 4.5, 294.0, ly + 4.5, S.DASH_PATTERN))
    s.append(S.text(299.0, ly + 7.5, "signed claim", S.BODY_PT))

    s.append("</svg>")
    S.write_svg_and_pdf(SVG, PDF, s)


if __name__ == "__main__":
    main()
