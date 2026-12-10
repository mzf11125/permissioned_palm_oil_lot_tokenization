"""Shared visual style and SVG/PDF helpers for Paper A figures.

Enforces a single serif font family matching IEEEtran (Times), consistent
grayscale palette, 1.5 px rounded rectangles, and standard font sizes:
  - Titles: 10 pt bold
  - Body: 9 pt regular (or bold for subheadings)
  - Edge labels: 8.5 pt italic
  - Captions: 10 pt regular
"""

from __future__ import annotations

import html
import subprocess
from pathlib import Path

FONT = "TeX Gyre Termes, Nimbus Roman, Liberation Serif, Times New Roman, serif"

TITLE_PT = 10.0
BODY_PT = 9.0
EDGE_PT = 8.5
CAPTION_PT = 10.0

INK = "#000000"
FILL_WHITE = "#ffffff"
FILL_GRAY = "#e6e6e6"
DIVIDER_GRAY = "#b3b3b3"

STROKE_W = 1.5
CORNER_R = 5.0
DASH_PATTERN = "4 3"


def esc(value: str) -> str:
    return html.escape(value, quote=False)


def svg_open(w: float, h: float) -> list[str]:
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}pt" height="{h}pt" '
        f'viewBox="0 0 {w} {h}">',
        "<defs>",
        '<marker id="head" viewBox="0 0 10 10" refX="9" refY="5" '
        'markerWidth="5.5" markerHeight="5.5" orient="auto">',
        f'<path d="M 0 0 L 10 5 L 0 10 z" fill="{INK}"/>',
        "</marker>",
        "</defs>",
        f'<rect width="{w}" height="{h}" fill="{FILL_WHITE}"/>',
    ]


def text(
    x: float,
    y: float,
    value: str,
    size: float = BODY_PT,
    bold: bool = False,
    anchor: str = "start",
    fill: str = INK,
    italic: bool = False,
) -> str:
    wt = ' font-weight="bold"' if bold else ""
    st = ' font-style="italic"' if italic else ""
    return (
        f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-family="{FONT}" '
        f'font-size="{size}"{wt}{st} fill="{fill}">{esc(value)}</text>'
    )


def rrect(
    x: float,
    y: float,
    w: float,
    h: float,
    fill: str = FILL_WHITE,
    stroke: str = INK,
    sw: float = STROKE_W,
    rx: float = CORNER_R,
    dash: str = "",
) -> str:
    da = f' stroke-dasharray="{dash}"' if dash else ""
    return (
        f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" '
        f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}"{da}/>'
    )


def hline(
    x1: float,
    x2: float,
    y: float,
    color: str = INK,
    sw: float = 0.75,
    dash: str = "",
) -> str:
    da = f' stroke-dasharray="{dash}"' if dash else ""
    return (
        f'<line x1="{x1}" y1="{y}" x2="{x2}" y2="{y}" '
        f'stroke="{color}" stroke-width="{sw}"{da}/>'
    )


def vline(
    x: float,
    y1: float,
    y2: float,
    color: str = DIVIDER_GRAY,
    sw: float = 0.75,
) -> str:
    return (
        f'<line x1="{x}" y1="{y1}" x2="{x}" y2="{y2}" '
        f'stroke="{color}" stroke-width="{sw}"/>'
    )


def arrow(
    x1: float,
    y1: float,
    x2: float,
    y2: float,
    dash: str = "",
    sw: float = 1.2,
) -> str:
    da = f' stroke-dasharray="{dash}"' if dash else ""
    return (
        f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{INK}" '
        f'stroke-width="{sw}"{da} marker-end="url(#head)"/>'
    )


def write_svg_and_pdf(svg_path: Path, pdf_path: Path, lines: list[str]) -> None:
    svg_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    conv = "import cairosvg,sys;cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    raw = pdf_path.with_suffix(".raw.pdf")
    subprocess.run(["/usr/bin/python3", "-c", conv, str(svg_path), str(raw)], check=True)
    subprocess.run(
        [
            "gs",
            "-q",
            "-dNOPAUSE",
            "-dBATCH",
            "-sDEVICE=pdfwrite",
            "-dCompatibilityLevel=1.4",
            "-dEmbedAllFonts=true",
            "-dSubsetFonts=true",
            f"-sOutputFile={pdf_path}",
            str(raw),
        ],
        check=True,
    )
    raw.unlink()
    print("wrote", svg_path)
    print("wrote", pdf_path)
