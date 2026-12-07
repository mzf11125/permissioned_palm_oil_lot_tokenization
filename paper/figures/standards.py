#!/usr/bin/env python3
"""Render fig-standards (four panel comparison of candidate token standards).

Drawn at its printed width (516 pt, the IEEEtran text width) so the font sizes
below are the sizes that appear on paper. Colors match the earlier version.
Conversion uses cairosvg from /usr/bin/python3.

Run:
  /usr/bin/python3 paper/figures/standards.py
"""

from pathlib import Path
import html
import subprocess

HERE = Path(__file__).resolve().parent
SVG = HERE / "fig-standards.svg"
PDF = HERE / "fig-standards.pdf"
W = 516.0
SANS = "Helvetica, Arial, sans-serif"
MONO = "Courier, monospace"
BODY = 7.5
PANEL_W = 124.5
GAP = (W - 1.0 - 4 * PANEL_W) / 3
TOP = 22.0

# Each item is (text, kind). kind: "t" normal, "g" gray (weak), "m" mono code.
PANELS = [
    ("ERC-1155 Multi-Token", "Status: Final (2018)", [
        ("State Architecture", [("Nested mapping by ID", "t"), ("id ⇒ (acct ⇒ bal)", "m")]),
        ("Lot Representation", [("Native multi-lot support", "t"), ("Batch transfer interface", "t")]),
        ("Compliance & Identity", [("None native (app-level)", "g")]),
    ], ["+ No identity setup gas", "+ Lowest full-stack deploy gas", "- Unrestricted transfers"]),
    ("ERC-1400 Partitioned", "Status: Closed Issue (1411)", [
        ("State Architecture", [("Partitioned ERC-20", "t"), ("bytes32 partition", "m")]),
        ("Lot Representation", [("Lots as partition tranches", "t"), ("Document hashes (1643)", "t")]),
        ("Compliance & Identity", [("canTransferByPartition", "m")]),
    ], ["+ Document attachment", "- Highest split gas (harness)", "- Unmerged EIP spec"]),
    ("ERC-3643 (T-REX)", "Status: Final (2021)", [
        ("State Architecture", [("ERC-20 permissioned", "t"), ("Modular multi-contract", "t")]),
        ("Lot Representation", [("Single fungible lot/token", "g"), ("Requires lot wrapper", "g")]),
        ("Compliance & Identity", [("ONCHAINID Registry", "t")]),
    ], ["+ Institutional KYC/AML", "+ On-chain identity claims", "- Highest onboarding gas"]),
    ("ERC-7518 (DyCIST)", "Status: Review (2023)", [
        ("State Architecture", [("Extends ERC-1155", "t"), ("Partition IDs & vouchers", "t")]),
        ("Lot Representation", [("Native lot partitions", "t"), ("Token wrapping interop", "t")]),
        ("Compliance & Identity", [("Dynamic signed vouchers", "t")]),
    ], ["+ Multi-lot + compliance", "+ Optional signed vouchers", "- Draft / Review status"]),
]


def esc(v: str) -> str:
    return html.escape(v, quote=False)


def t(x, y, v, size=BODY, bold=False, anchor="start", fill="#000000", mono=False):
    fam = MONO if mono else SANS
    wt = ' font-weight="bold"' if bold else ""
    return (f'<text x="{x}" y="{y}" font-family="{fam}" font-size="{size}"{wt} '
            f'text-anchor="{anchor}" fill="{fill}">{esc(v)}</text>')


def main() -> None:
    PH = 160.0
    H = TOP + PH + 0.5
    s = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" viewBox="0 0 {W} {H}">',
        f'<rect width="{W}" height="{H}" fill="#ffffff"/>',
        f'<rect x="0.5" y="0.5" width="{W - 1}" height="17" rx="3" fill="#242424" stroke="#000000" stroke-width="1"/>',
        t(W / 2, 12.5, "Comparison of Ethereum Token Standards for Physical Commodity Lot Traceability",
          8.5, True, "middle", "#ffffff"),
    ]
    for i, (name, status, sections, verdict) in enumerate(PANELS):
        x = 0.5 + i * (PANEL_W + GAP)
        cx = x + PANEL_W / 2
        tx = x + 6
        s.append(f'<rect x="{x}" y="{TOP}" width="{PANEL_W}" height="{PH}" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1"/>')
        s.append(f'<rect x="{x}" y="{TOP}" width="{PANEL_W}" height="25" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1"/>')
        s.append(t(cx, TOP + 11, name, 8, True, "middle"))
        s.append(t(cx, TOP + 21, status, 7.5, False, "middle", "#4f4f4f"))
        y = TOP + 37
        for head, items in sections:
            s.append(t(tx, y, head, BODY, True))
            for txt, kind in items:
                y += 10
                fill = "#737373" if kind == "g" else "#242424"
                if kind == "m":
                    s.append(t(tx, y, "•", BODY, False, "start", fill))
                    s.append(t(tx + 7, y, txt, 7, False, "start", fill, True))
                else:
                    s.append(t(tx, y, "• " + txt, BODY, False, "start", fill))
            y += 14
        by = TOP + PH - 36
        s.append(f'<rect x="{x + 3}" y="{by}" width="{PANEL_W - 6}" height="33" rx="2" fill="#ffffff" stroke="#d3d3d3" stroke-width="0.8"/>')
        for k, v in enumerate(verdict):
            s.append(t(tx, by + 11 + 10 * k, v, BODY, True))
    s.append("</svg>")
    SVG.write_text("\n".join(s) + "\n", encoding="utf-8")
    conv = "import cairosvg,sys;cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    subprocess.run(["/usr/bin/python3", "-c", conv, str(SVG), str(PDF)], check=True)
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
