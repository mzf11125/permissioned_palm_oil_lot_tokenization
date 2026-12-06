#!/usr/bin/env python3
"""Render the signed geospatial claim flow as vector SVG and PDF.

Pure Python SVG generation, then cairosvg from /usr/bin/python3. The figure is sized
for one IEEE column (252 pt) with 8 pt body text and 9 pt title text.

Run:
  /usr/bin/python3 paper/figures/claim_flow.py
"""

from pathlib import Path
import subprocess
import html

HERE = Path(__file__).resolve().parent
SVG = HERE / "fig-claim-flow.svg"
PDF = HERE / "fig-claim-flow.pdf"
W, H = 252.0, 398.0


def esc(text: str) -> str:
    return html.escape(text, quote=False)


def box(x: float, y: float, w: float, h: float, lines: list[str], fill: str = "white") -> str:
    parts = [
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="2" '
        f'fill="{fill}" stroke="black" stroke-width="0.8"/>'
    ]
    start = y + 10
    for i, line in enumerate(lines):
        parts.append(
            f'<text x="{x + 5}" y="{start + i * 10:.1f}" font-family="Helvetica, Arial, sans-serif" '
            f'font-size="8" fill="black">{esc(line)}</text>'
        )
    return "".join(parts)


def arrow(x1: float, y1: float, x2: float, y2: float) -> str:
    return (
        f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#404040" '
        f'stroke-width="0.8" marker-end="url(#head)"/>'
    )


def main() -> None:
    s = [
        "SVG_HEADER",
        '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5" markerHeight="5" orient="auto">'
        '<path d="M 0 0 L 10 5 L 0 10 z" fill="#404040"/></marker></defs>',
        f'<text x="{W / 2}" y="12" text-anchor="middle" font-family="Helvetica, Arial, sans-serif" '
        f'font-size="9" font-weight="bold" fill="black">Signed geospatial claim flow</text>',
    ]

    GAP = 10.0
    y = 20.0
    stages = [
        (["External geospatial verifier (prior work)",
          "signs lotId, plotCommitment, verdict, epoch,",
          "validUntil and nonce with the issuer key"], "#f2f2f2"),
        (["Plot commitment script",
          "canonicalizes real corpus coordinates and hashes",
          "the packed list with keccak256"], "white"),
        (["bindPlot(lotId, commitment)",
          "agent stores the plot binding for the lot"], "white"),
        (["acceptGeospatialClaim(claim, signature)",
          "checks EIP-712 signature, lot id, plot binding,",
          "verdict Pass, expiry and per lot nonce;",
          "writes digest and expiry into the claim gate"], "white"),
        (["Claim gate on the lot",
          "claimRequired, complianceClaimHash, claimExpiry"], "#f2f2f2"),
    ]
    for lines, fill in stages:
        h = 10 * len(lines) + 4
        s.append(box(6, y, 240, h, lines, fill=fill))
        y += h
        s.append(arrow(126, y, 126, y + GAP))
        y += GAP
    # Fan out from the claim gate to the three gated calls.
    y_fan = y - GAP
    for x, label in [(6, "transferLot"), (91, "split"), (176, "merge")]:
        s.append(arrow(126, y_fan, x + 35, y + 1))
        s.append(box(x, y + 1, 70, 44, [label, "gate", "checked"]))
    y += 1 + 44
    H_total = y + 18
    s.append(
        f'<text x="{W / 2}" y="{H_total - 3}" text-anchor="middle" font-family="Helvetica, Arial, sans-serif" '
        f'font-size="8" fill="#404040">No geometry is processed on chain</text>'
    )
    s[0] = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H_total}pt" '
            f'viewBox="0 0 {W} {H_total}">')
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
