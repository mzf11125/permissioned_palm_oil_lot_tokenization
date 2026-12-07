#!/usr/bin/env python3
"""Illustrated two layer signed claim flow (Fig. 4, one IEEE column, 252 pt).

Top band: external geospatial layer. Bottom band: token layer of this paper.
All artwork is original vector art from icons.py. SVG via pure Python, PDF via
cairosvg, then Ghostscript rewrite to drop the cairo transparency page group.

Run:
  /usr/bin/python3 paper/figures/claim_flow.py
"""

from pathlib import Path
import html
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import icons as I  # noqa: E402

SVG = HERE / "fig-claim-flow.svg"
PDF = HERE / "fig-claim-flow.pdf"
W, H = 252.0, 250.0
GRAY = "#444444"
BAND_OUT = "#fbf4e4"
BAND_ON = "#c3dedd"


def text(x, y, value, size=7, bold=False, anchor="start", fill=I.INK):
    wt = ' font-weight="bold"' if bold else ""
    return (f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="Helvetica" '
            f'font-size="{size}"{wt} fill="{fill}">{html.escape(value, quote=False)}</text>')


def band(x, y, w, h, fill, stroke, seed):
    d = I.wob(I.rrect_pts(x, y, w, h, 6), True, fill, 0.3, seed, 1.2)
    return d.replace(f'stroke="{I.INK}"', f'stroke="{stroke}"')


def arrow(x1, y1, x2, y2, dash=""):
    da = f' stroke-dasharray="{dash}"' if dash else ""
    return (f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{GRAY}" '
            f'stroke-width="1"{da} marker-end="url(#head)"/>')


def badge(x, y, n):
    return (f'<circle cx="{x}" cy="{y}" r="5.5" fill="{I.INK}"/>'
            + text(x, y + 2.5, str(n), 7, True, "middle", "white"))


def main():
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}pt" height="{H}pt" '
         f'viewBox="0 0 {W} {H}">',
         '<defs><marker id="head" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="5" '
         f'markerHeight="5" orient="auto"><path d="M 0 0 L 10 5 L 0 10 z" fill="{GRAY}"/>'
         '</marker></defs>']

    # ---------------- top band: geospatial layer (external)
    s.append(band(0.6, 0.6, W - 1.2, 85, BAND_OUT, I.OUT_ACC, 3))
    s.append(text(7, 11, "Geospatial layer (external, not done by this paper)", 7.5, True,
                  fill=I.OUT_TXT))
    s.append(I.icon(I.satellite(), 30, 29, 0.9))
    s.append(text(48, 27, "satellite", 7))
    for (cx, cy, sc, rot), fill in zip(
            [(20, 56, 1.15, 0), (46, 60, 1.0, 0), (70, 55, 1.1, 0)],
            ["#e8d5a0", "#f0e2bb", "#e8d5a0"]):
        s.append(I.icon(I.plot_polygon(fill, True, int(cx)), cx, cy, sc))
    s.append(text(45, 80, "oil palm plots", 7, False, "middle"))
    s.append(I.icon(I.magnifier(), 104, 52, 1.3))
    s.append(text(104, 80, "verifier", 7, False, "middle"))
    s.append(arrow(120, 54, 146, 54))
    s.append(I.icon(I.stamp(), 163, 52, 1.5))
    s.append(text(180, 50, "signed verdict:", 7, False))
    s.append(text(180, 60, "Pass", 7.5, True))

    # ---------------- boundary and the signed claim crossing it
    by = 96.0
    s.append(f'<line x1="0" y1="{by}" x2="{W}" y2="{by}" stroke="{I.INK}" '
             'stroke-width="1.2" stroke-dasharray="5 3"/>')
    s.append(f'<rect x="12" y="{by - 12}" width="44" height="24" fill="white"/>')
    s.append(I.icon(I.envelope(), 34, by, 1.2))
    s.append(arrow(34, by + 11, 34, 122))
    s.append(text(62, by + 9, "signed claim: lot id, plot fingerprint,", 7, True))
    s.append(text(62, by + 18, "verdict, expiry, one time counter", 7, True))

    # ---------------- bottom band: token layer
    top2 = 123.0
    s.append(band(0.6, top2, W - 1.2, H - top2 - 0.6, BAND_ON, I.ON_ACC, 5))
    s.append(text(7, top2 + 11, "Token layer (this paper, on chain)", 7.5, True, fill=I.ON_TXT))

    ya = top2 + 27       # row 1 centre
    s.append(badge(10, ya, 1))
    s.append(I.icon(I.plot_polygon("#e8d5a0", False, 7), 28, ya, 0.9))
    s.append(arrow(40, ya, 50, ya))
    s.append(I.icon(I.mint_tag(), 66, ya, 0.75))
    s.append(text(86, ya - 2, "Only a fingerprint (hash) of the plot is", 7))
    s.append(text(86, ya + 7, "stored, no map data on chain", 7))

    yb = ya + 29
    s.append(badge(10, yb, 2))
    s.append(I.icon(I.checklist(), 34, yb, 0.95))
    s.append(text(86, yb - 2, "Contract checks signature, lot, plot", 7))
    s.append(text(86, yb + 7, "fingerprint, expiry and one time counter", 7))

    yc = yb + 32
    s.append(badge(10, yc, 3))
    s.append(I.icon(I.padlock(), 30, yc - 2, 0.95))
    s.append(text(30, yc + 20, "claim gate", 7, True, "middle"))
    s.append(badge(102, yc - 15, 4))
    s.append(arrow(46, yc - 2, 100, yc - 2))
    s.append(text(73, yc - 5, "open", 7, False, "middle"))
    for cx, ic, lab in [(122, I.truck_lock, "transfer"), (170, I.split_blocks, "split"),
                        (218, I.merge_blocks, "merge")]:
        s.append(I.icon(ic(), cx, yc - 2, 0.8))
        s.append(text(cx, yc + 20, lab, 7, False, "middle"))
    s.append(text(W / 2, H - 5, "Coordinates are never stored on chain", 7, False, "middle", GRAY))
    s.append("</svg>")
    SVG.write_text("\n".join(s) + "\n", encoding="utf-8")

    conv = "import cairosvg,sys;cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    raw = PDF.with_suffix(".raw.pdf")
    subprocess.run(["/usr/bin/python3", "-c", conv, str(SVG), str(raw)], check=True)
    subprocess.run(["gs", "-q", "-dNOPAUSE", "-dBATCH", "-sDEVICE=pdfwrite",
                    "-dCompatibilityLevel=1.4", "-dEmbedAllFonts=true",
                    "-dSubsetFonts=true", f"-sOutputFile={PDF}", str(raw)], check=True)
    raw.unlink()
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
