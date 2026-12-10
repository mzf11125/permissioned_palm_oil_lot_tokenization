#!/usr/bin/env python3
"""Render fig-standards (four panel comparison of candidate token standards).

Drawn at its printed width (516 pt, the IEEEtran text width) so the font sizes
below are the sizes that appear on paper. Uses the shared grayscale serif style
from style.py.

Run:
  /usr/bin/python3 paper/figures/standards.py
"""

from __future__ import annotations

import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import style as S  # noqa: E402

SVG = HERE / "fig-standards.svg"
PDF = HERE / "fig-standards.pdf"
W = 516.0
PANEL_W = 123.0
GAP = (W - 2.0 - 4 * PANEL_W) / 3.0
TOP = 24.0

PANELS = [
    (
        "ERC-1155 Multi-Token",
        "Status: Final (2018)",
        [
            ("State Architecture", ["Nested mapping by ID", "Batch to owner to quantity"]),
            ("Lot Representation", ["Native multi-lot support", "Batch transfer interface"]),
            ("Compliance & Identity", ["None native (app-level)"]),
        ],
        ["No identity setup gas", "Lowest full stack deploy gas", "Unrestricted transfers"],
    ),
    (
        "ERC-1400 Partitioned",
        "Status: Closed Issue (1411)",
        [
            ("State Architecture", ["Partitioned ERC-20", "Labelled partition"]),
            ("Lot Representation", ["Lots as partition tranches", "Document hashes (1643)"]),
            ("Compliance & Identity", ["Partition transfer check"]),
        ],
        ["Document attachment", "Highest split gas", "Unmerged EIP spec"],
    ),
    (
        "ERC-3643 (T-REX)",
        "Status: Final (2021)",
        [
            ("State Architecture", ["ERC-20 permissioned", "Modular multi-contract"]),
            ("Lot Representation", ["Single fungible lot/token", "Requires lot wrapper"]),
            ("Compliance & Identity", ["ONCHAINID Registry"]),
        ],
        ["Institutional KYC and AML", "On chain identity claims", "Highest onboarding gas"],
    ),
    (
        "ERC-7518 (DyCIST)",
        "Status: Review (2023)",
        [
            ("State Architecture", ["Extends ERC-1155", "Partition IDs & vouchers"]),
            ("Lot Representation", ["Native lot partitions", "Token wrapping interop"]),
            ("Compliance & Identity", ["Dynamic signed vouchers"]),
        ],
        ["Multi lot plus compliance", "Optional signed vouchers", "Draft or review status"],
    ),
]


def main() -> None:
    ph = 176.0
    h = TOP + ph + 1.0
    s = S.svg_open(W, h)
    s.append(S.rrect(1.0, 1.0, W - 2.0, 19.0, S.FILL_GRAY, S.INK, S.STROKE_W))
    s.append(
        S.text(
            W / 2,
            13.5,
            "Comparison of Ethereum Token Standards for Physical Commodity Lot Traceability",
            S.TITLE_PT,
            bold=True,
            anchor="middle",
        )
    )

    for i, (name, status, sections, verdict) in enumerate(PANELS):
        x = 1.0 + i * (PANEL_W + GAP)
        cx = x + PANEL_W / 2
        tx = x + 6.0
        s.append(S.rrect(x, TOP, PANEL_W, ph, S.FILL_WHITE, S.INK, S.STROKE_W))
        s.append(S.rrect(x, TOP, PANEL_W, 27.0, S.FILL_GRAY, S.INK, S.STROKE_W))
        s.append(S.text(cx, TOP + 12.0, name, S.TITLE_PT, bold=True, anchor="middle"))
        s.append(S.text(cx, TOP + 23.0, status, S.BODY_PT, bold=False, anchor="middle"))

        y = TOP + 39.0
        for head, items in sections:
            s.append(S.text(tx, y, head, S.BODY_PT, bold=True))
            for txt in items:
                y += 10.5
                s.append(S.text(tx, y, "• " + txt, S.BODY_PT))
            y += 13.5

        by = TOP + ph - 49.0
        s.append(S.rrect(x + 4.0, by, PANEL_W - 8.0, 45.0, S.FILL_GRAY, S.INK, 1.0, 4.0))
        s.append(S.text(tx + 1.0, by + 11.0, "Harness observations", S.BODY_PT, bold=True))
        for k, v in enumerate(verdict):
            s.append(S.text(tx + 1.0, by + 22.0 + 10.0 * k, v, S.BODY_PT))

    s.append("</svg>")
    S.write_svg_and_pdf(SVG, PDF, s)


if __name__ == "__main__":
    main()
