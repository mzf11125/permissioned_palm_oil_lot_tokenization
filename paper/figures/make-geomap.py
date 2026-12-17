#!/usr/bin/env python3
"""Render IEEE double-column geospatial reference map (overview + 6 plot insets).

Outputs:
  - paper/figures/fig-geomap.pdf (TeX Gyre Termes 8 pt; vector overview + native-raster insets)
  - docs/fig-geomap.png (300 dpi copy for repository README)
  - ~/.cache/tawf-lead/palm-geomap-preview.png (300 dpi preview)
"""

from __future__ import annotations

import argparse
import csv
import json
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
from matplotlib import font_manager
import matplotlib.pyplot as plt
from matplotlib.collections import PatchCollection
from matplotlib.lines import Line2D
from matplotlib.patches import FancyBboxPatch, Patch, Polygon as MplPolygon
import matplotlib.gridspec as gridspec
import numpy as np
import rasterio
from rasterio.windows import bounds as win_bounds, from_bounds
from shapely.geometry import box, shape

ROOT = Path(__file__).resolve().parent.parent.parent
DEFAULT_TILES_DIR = Path(
    os.environ.get("EUDR_TILES_DIR", str(Path.home() / ".cache/tawf-lead/geo-tiles"))
)
JRC_COG_URL = (
    "/vsicurl/https://data.source.coop/epoch/jrc-global-forest-cover-2020/v4/"
    "JRC_GFC2020_V4_COG.tif"
)
HANSEN_BASE_URL = (
    "/vsicurl/https://storage.googleapis.com/earthenginepartners-hansen/GFC-2025-v1.13"
)


def open_jrc_dataset(tiles_dir: Path, lat: float):
    local_name = "JRC_GFC2020_V4_N10_E100.tif" if lat >= 0 else "JRC_GFC2020_V4_N0_E100.tif"
    local_path = tiles_dir / local_name
    source = str(local_path) if local_path.exists() else JRC_COG_URL
    return rasterio.open(source), source


def hansen_tile_name(lon: float, lat: float) -> str:
    lat_deg = (math.floor(lat / 10.0) + 1) * 10
    lat_hemi = "N" if lat_deg >= 0 else "S"
    lon_deg = math.floor(lon / 10.0) * 10
    lon_hemi = "E" if lon_deg >= 0 else "W"
    return f"{abs(lat_deg):02d}{lat_hemi}_{abs(lon_deg):03d}{lon_hemi}"


def open_hansen_dataset(tiles_dir: Path, lon: float, lat: float):
    tile = hansen_tile_name(lon, lat)
    filename = f"Hansen_GFC-2025-v1.13_lossyear_{tile}.tif"
    local_path = tiles_dir / filename
    source = str(local_path) if local_path.exists() else f"{HANSEN_BASE_URL}/{filename}"
    return rasterio.open(source), source
LAYERS_DIR = Path(
    os.environ.get(
        "EUDR_LAYERS_DIR",
        str(Path.home() / "Documents/Github/thesis-paper/prototype/data/layers"),
    )
)
PLOTS_PATH = ROOT / "script/plots.geojson"
VERDICTS_PATH = ROOT / "results/geospatial-e2e/anvil-gatefix/summary.csv"
REAL_PLOTS_PATH = ROOT / "results/real-oilpalm-plots/plots.geojson"
REAL_VERDICTS_PATH = ROOT / "results/real-oilpalm-plots/verdicts.json"
DESCALS_DIR = Path(
    os.environ.get("DESCALS_TILES_DIR", str(Path.home() / ".cache/tawf-lead/geo-tiles/descals"))
)
OUT_PDF = ROOT / "paper/figures/fig-geomap.pdf"
OUT_DOCS_PNG = ROOT / "docs/fig-geomap.png"
OUT_PREVIEW_PNG = Path.home() / ".cache/tawf-lead/palm-geomap-preview.png"
OUT_REAL_PDF = ROOT / "paper/figures/fig-geomap-real.pdf"
OUT_REAL_DOCS_PNG = ROOT / "docs/fig-geomap-real.png"
OUT_REAL_PREVIEW_PNG = Path.home() / ".cache/tawf-lead/palm-geomap-real-preview.png"
OUT_COL_PDF = ROOT / "paper/figures/fig-geomap-col.pdf"
OUT_COL_PREVIEW_PNG = Path.home() / ".cache/tawf-lead/palm-geomap-col-preview.png"
OUT_WIDE_PDF = ROOT / "paper/figures/fig-geomap-wide.pdf"
OUT_WIDE_PREVIEW_PNG = Path.home() / ".cache/tawf-lead/palm-geomap-wide-preview.png"

for _font_file in (
    "/usr/share/fonts/texlive-newtx/TeXGyreTermesX-Regular.otf",
    "/usr/share/fonts/texlive-newtx/TeXGyreTermesX-Bold.otf",
    "/usr/share/fonts/texlive-newtx/TeXGyreTermesX-Italic.otf",
):
    if Path(_font_file).exists():
        font_manager.fontManager.addfont(_font_file)
font_manager.fontManager.ttflist = [
    f for f in font_manager.fontManager.ttflist
    if not (f.name == "TeX Gyre TermesX" and "Slanted" in f.fname)
]

plt.rcParams.update({
    "text.usetex": False,
    "pdf.fonttype": 42,
    "ps.fonttype": 42,
    "font.family": "TeX Gyre TermesX",
    "font.size": 8.0,
    "axes.titlesize": 8.0,
    "axes.labelsize": 8.0,
    "xtick.labelsize": 7.0,
    "ytick.labelsize": 7.0,
    "legend.fontsize": 7.0,
    "hatch.linewidth": 0.45,
    "axes.linewidth": 0.6,
})

# Palette (black, white and gray shades only, hatching and line styles separate series)
COL_LAND = "#F2F2F2"
COL_LAND_EDGE = "#8C8C8C"
COL_FOREST = "#D9D9D9"
COL_LOSS = "#8A8A8A"
COL_PROT = "#4F4F4F"
COL_OILPALM = "#BFBFBF"

VERDICT_STYLE = {
    "Pass": {"color": "#111111", "ls": "-", "marker": "o", "lw": 1.6},
    "Review": {"color": "#111111", "ls": "--", "marker": "s", "lw": 1.6},
    "Fail": {"color": "#111111", "ls": ":", "marker": "^", "lw": 1.8},
}


def _geom_patches(geoms, **kwargs) -> PatchCollection:
    patches = []
    for geom in geoms:
        if geom.is_empty:
            continue
        if geom.geom_type == "Polygon":
            patches.append(MplPolygon(list(geom.exterior.coords), closed=True))
        elif geom.geom_type == "MultiPolygon":
            for part in geom.geoms:
                patches.append(MplPolygon(list(part.exterior.coords), closed=True))
    return PatchCollection(patches, **kwargs)


def _load_geoms(path: Path, clip_box=None):
    data = json.loads(path.read_text(encoding="utf-8"))
    out = []
    for feat in data.get("features", []):
        geom = feat.get("geometry")
        if not geom:
            continue
        shp = shape(geom)
        if clip_box is not None:
            if not shp.intersects(clip_box):
                continue
            shp = shp.intersection(clip_box)
        if not shp.is_empty:
            out.append(shp)
    return out


def _draw_overview_base(ax_ov, ov_bounds, land_geoms, forest_geoms, prot_geoms, loss_geoms, title):
    ax_ov.set_facecolor("#FFFFFF")  # plain white sea
    ax_ov.add_collection(_geom_patches(land_geoms, facecolor=COL_LAND, edgecolor=COL_LAND_EDGE, linewidths=0.4, zorder=1))
    ax_ov.add_collection(_geom_patches(forest_geoms, facecolor=COL_FOREST, edgecolor="none", alpha=0.85, zorder=2))
    ax_ov.add_collection(_geom_patches(prot_geoms, facecolor="none", edgecolor=COL_PROT, hatch="////", linewidths=0.55, zorder=3))
    ax_ov.add_collection(_geom_patches(loss_geoms, facecolor=COL_LOSS, edgecolor="none", alpha=0.85, zorder=4))
    ax_ov.set_xlim(ov_bounds[0], ov_bounds[2])
    ax_ov.set_ylim(ov_bounds[1], ov_bounds[3])
    ax_ov.set_aspect("equal", adjustable="box")
    ax_ov.set_title(title, pad=4)
    ax_ov.set_xticks([100, 101, 102, 103, 104])
    ax_ov.set_xticklabels(["100°E", "101°E", "102°E", "103°E", "104°E"])
    ax_ov.set_yticks([-1, 0, 1, 2])
    ax_ov.set_yticklabels(["1°S", "0°", "1°N", "2°N"])
    ax_ov.annotate(
        "N", xy=(0.94, 0.94), xytext=(0.94, 0.84),
        xycoords="axes fraction", textcoords="axes fraction",
        ha="center", va="center", fontsize=7.5, fontweight="normal",
        arrowprops=dict(arrowstyle="-|>", lw=0.8, color="#111111"),
        zorder=8,
    )
    sx0, sy0 = 100.12, -1.22
    ax_ov.plot([sx0, sx0 + 0.45], [sy0, sy0], color="#111111", lw=1.6, zorder=8)
    ax_ov.text(sx0 + 0.225, sy0 + 0.04, "50 km", ha="center", va="bottom", fontsize=6.5, zorder=8)


def _export_outputs(fig, out_pdf: Path, out_docs_png: Path, out_preview_png: Path) -> None:
    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    out_docs_png.parent.mkdir(parents=True, exist_ok=True)
    out_preview_png.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_pdf, bbox_inches="tight", pad_inches=0.04)
    plt.close(fig)
    subprocess.run(
        ["pdftoppm", "-png", "-r", "300", "-singlefile", str(out_pdf), str(out_preview_png.with_suffix(""))],
        check=True,
    )
    shutil.copyfile(out_preview_png, out_docs_png)
    print(f"wrote {out_pdf}, {out_docs_png}, {out_preview_png}")


def _draw_inset_scalebar(ax, ibounds) -> None:
    sbx, sby = ibounds[0] + 0.00065, ibounds[1] + 0.00075
    box_w, box_h = 0.00245, 0.00155
    bg = FancyBboxPatch(
        (sbx - 0.00028, sby - 0.00028), box_w, box_h,
        boxstyle="round,pad=0.00015,rounding_size=0.00025",
        facecolor="white", edgecolor="#CCCCCC", linewidth=0.45, alpha=0.92, zorder=6,
    )
    ax.add_patch(bg)
    ax.plot([sbx, sbx + 0.0018], [sby, sby], color="#111111", lw=1.2, zorder=7)
    ax.text(sbx + 0.0009, sby + 0.00032, "200 m", ha="center", va="bottom", fontsize=6.4, zorder=7)


def _render_real_figure(ov_bounds, land_geoms, forest_geoms, prot_geoms, loss_geoms, jrc_cache, hansen_cache) -> None:
    real_plots = json.loads(REAL_PLOTS_PATH.read_text(encoding="utf-8"))["features"]
    real_verdicts_list = json.loads(REAL_VERDICTS_PATH.read_text(encoding="utf-8"))["results"]
    real_verdicts = {r["plot_id"]: r["verdict"] for r in real_verdicts_list}

    fig = plt.figure(figsize=(7.16, 3.95))
    outer = gridspec.GridSpec(
        1, 2, figure=fig, width_ratios=[1.22, 1.0], wspace=0.14,
        left=0.055, right=0.985, top=0.935, bottom=0.13
    )

    ax_ov = fig.add_subplot(outer[0])
    _draw_overview_base(
        ax_ov, ov_bounds, land_geoms, forest_geoms, prot_geoms, loss_geoms,
        "Riau overview and six real oil palm locations (A to F)"
    )

    real_offsets = {
        "real-op-1": (0.20, 0.16),
        "real-op-2": (0.18, -0.10),
        "real-op-3": (0.16, -0.10),
        "real-op-4": (-0.28, 0.14),
        "real-op-5": (-0.28, 0.14),
        "real-op-6": (0.18, 0.10),
    }
    letters = "ABCDEF"
    for idx, feat in enumerate(real_plots):
        pid = feat["properties"]["id"]
        verdict = real_verdicts[pid]
        st = VERDICT_STYLE[verdict]
        shp = shape(feat["geometry"])
        cx, cy = shp.centroid.x, shp.centroid.y
        ax_ov.plot(
            cx, cy, marker="D", markersize=5.2,
            color=st["color"], markeredgecolor="#FFFFFF", markeredgewidth=0.6, zorder=6
        )
        dx, dy = real_offsets.get(pid, (0.15, 0.15))
        ax_ov.annotate(
            letters[idx], xy=(cx, cy), xytext=(cx + dx, cy + dy),
            fontsize=7.0, fontweight="normal", color="#111111",
            bbox=dict(boxstyle="round,pad=0.15", fc="white", ec=st["color"], lw=0.65, alpha=0.94),
            arrowprops=dict(arrowstyle="-", color="#444444", lw=0.45, shrinkA=0, shrinkB=2),
            zorder=7,
        )

    handles = [
        Patch(facecolor=COL_FOREST, edgecolor="none", label="JRC 2020 forest"),
        Patch(facecolor=COL_OILPALM, edgecolor="none", label="Descals oil palm"),
        Patch(facecolor=COL_LOSS, edgecolor="none", label="Hansen loss 2021 to 2025"),
        Patch(facecolor="none", edgecolor=COL_PROT, hatch="////", label="OSM protected"),
        Line2D([0], [0], marker="D", color=VERDICT_STYLE["Pass"]["color"], ls="-", ms=4.3, lw=1.2, label="Real OP Pass (5)"),
        Line2D([0], [0], marker="D", color=VERDICT_STYLE["Review"]["color"], ls="--", ms=4.3, lw=1.2, label="Real OP Review (1)"),
    ]
    ax_ov.legend(
        handles=handles, loc="lower left", bbox_to_anchor=(0.01, 0.14),
        frameon=True, facecolor="white", framealpha=0.92, edgecolor="#CCCCCC",
        ncol=2, fontsize=6.4, handlelength=1.2, columnspacing=0.6, borderpad=0.32, labelspacing=0.22,
    )

    insets_gs = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=outer[1], hspace=0.32, wspace=0.12)
    pad_deg = 0.0045
    descals_cache = {}
    try:
        for idx, feat in enumerate(real_plots):
            pid = feat["properties"]["id"]
            yop = feat["properties"]["planting_year"]
            tile_name = feat["properties"]["tile"]
            verdict = real_verdicts[pid]
            st = VERDICT_STYLE[verdict]
            shp = shape(feat["geometry"])
            cx, cy = shp.centroid.x, shp.centroid.y
            ibounds = (cx - pad_deg, cy - pad_deg, cx + pad_deg, cy + pad_deg)
            ibox = box(*ibounds)

            ax = fig.add_subplot(insets_gs[idx // 2, idx % 2])
            ax.set_facecolor(COL_LAND)

            jrc_key = "N" if cy >= 0 else "S"
            if jrc_key not in jrc_cache:
                jrc_cache[jrc_key] = open_jrc_dataset(DEFAULT_TILES_DIR, cy)[0]
            jrc_ds = jrc_cache[jrc_key]
            jrc_win = from_bounds(*ibounds, jrc_ds.transform).round_offsets().round_lengths()
            jrc_arr = jrc_ds.read(1, window=jrc_win)
            jl, jb, jr, jt = win_bounds(jrc_win, jrc_ds.transform)
            jrc_rgba = np.zeros((jrc_arr.shape[0], jrc_arr.shape[1], 4), dtype=np.uint8)
            jrc_rgba[jrc_arr == 1] = (217, 217, 217, 230)
            ax.imshow(jrc_rgba, origin="upper", extent=(jl, jr, jb, jt), interpolation="none", rasterized=True, zorder=1)

            if tile_name not in descals_cache:
                descals_cache[tile_name] = rasterio.open(DESCALS_DIR / tile_name)
            des_ds = descals_cache[tile_name]
            des_win = from_bounds(*ibounds, des_ds.transform).round_offsets().round_lengths()
            des_arr = des_ds.read(1, window=des_win)
            dl, db, dr, dt = win_bounds(des_win, des_ds.transform)
            des_rgba = np.zeros((des_arr.shape[0], des_arr.shape[1], 4), dtype=np.uint8)
            des_rgba[des_arr > 0] = (191, 191, 191, 185)
            ax.imshow(des_rgba, origin="upper", extent=(dl, dr, db, dt), interpolation="none", rasterized=True, zorder=2)

            p_sub = [g.intersection(ibox) for g in prot_geoms if g.intersects(ibox)]
            if p_sub:
                ax.add_collection(_geom_patches(p_sub, facecolor="none", edgecolor=COL_PROT, hatch="////", linewidths=0.5, zorder=3))

            h_key = hansen_tile_name(cx, cy)
            if h_key not in hansen_cache:
                hansen_cache[h_key] = open_hansen_dataset(DEFAULT_TILES_DIR, cx, cy)[0]
            han_ds = hansen_cache[h_key]
            han_win = from_bounds(*ibounds, han_ds.transform).round_offsets().round_lengths()
            han_arr = han_ds.read(1, window=han_win)
            hl, hb, hr, ht = win_bounds(han_win, han_ds.transform)
            han_rgba = np.zeros((han_arr.shape[0], han_arr.shape[1], 4), dtype=np.uint8)
            han_rgba[(han_arr >= 21) & (han_arr <= 25)] = (138, 138, 138, 220)
            ax.imshow(han_rgba, origin="upper", extent=(hl, hr, hb, ht), interpolation="none", rasterized=True, zorder=4)

            print(f"real inset {letters[idx]} ({pid}): jrc={jrc_arr.shape}, descals={des_arr.shape}, hansen={han_arr.shape}")

            xs, ys = shp.exterior.xy
            ax.plot(xs, ys, color=st["color"], linestyle=st["ls"], linewidth=st["lw"], zorder=5)

            ax.set_xlim(ibounds[0], ibounds[2])
            ax.set_ylim(ibounds[1], ibounds[3])
            ax.set_aspect(1.0 / math.cos(math.radians(cy)), adjustable="box")
            ax.set_xticks([])
            ax.set_yticks([])
            ax.set_title(f"{letters[idx]}. Planted {yop} ({verdict})", fontsize=7.0, pad=2.5)

            if idx == 0:
                _draw_inset_scalebar(ax, ibounds)
    finally:
        for ds in descals_cache.values():
            ds.close()

    fig.text(
        0.5, 0.012,
        "A to F: plot shapes sampled from detected oil palm areas, no ownership data. Insets A to F share the 200 m scale.\n"
        "Sources: JRC GFC2020 v4, Hansen et al. (CC BY 4.0), Oil palm: Descals et al. 2024 (CC BY 4.0), © OpenStreetMap contributors (ODbL 1.0), Natural Earth.",
        ha="center", va="bottom", fontsize=6.4,
    )
    _export_outputs(fig, OUT_REAL_PDF, OUT_REAL_DOCS_PNG, OUT_REAL_PREVIEW_PNG)


def _add_sumatra_locator(ax_ov, ov_bounds) -> None:
    sum_bounds = (94.8, -6.2, 106.5, 6.2)
    sum_geoms = _load_geoms(LAYERS_DIR / "layer_supported_region_idn.geojson", box(*sum_bounds))
    ax_loc = ax_ov.inset_axes([0.02, 0.14, 0.25, 0.30])
    ax_loc.set_facecolor("#FFFFFF")
    ax_loc.add_collection(_geom_patches(sum_geoms, facecolor="#DCDCDC", edgecolor="#777777", linewidths=0.3, zorder=1))
    rx0, ry0, rx1, ry1 = ov_bounds
    rect = MplPolygon(
        [(rx0, ry0), (rx1, ry0), (rx1, ry1), (rx0, ry1)],
        closed=True, facecolor="none", edgecolor="#111111", linewidth=0.9, zorder=3,
    )
    ax_loc.add_patch(rect)
    ax_loc.set_xlim(sum_bounds[0], sum_bounds[2])
    ax_loc.set_ylim(sum_bounds[1], sum_bounds[3])
    ax_loc.set_aspect("equal", adjustable="box")
    ax_loc.set_xticks([])
    ax_loc.set_yticks([])
    for sp in ax_loc.spines.values():
        sp.set_linewidth(0.45)
        sp.set_color("#666666")
    ax_loc.text(0.5, 0.06, "Sumatra", transform=ax_loc.transAxes, ha="center", va="bottom", fontsize=5.6, color="#222222")


def _compute_hansen_loss_grid(ov_bounds, cell_deg: float = 0.04, min_share: float = 0.25, high_share: float = 0.40):
    """Aggregate Hansen 2021 to 2025 loss pixels (lossyear 21..25) into coarse grid cells.
    Uses two discrete opacity levels so hotspots show cleanly without clutter."""
    ox0, oy0, ox1, oy1 = ov_bounds
    nx = int(math.ceil((ox1 - ox0) / cell_deg))
    ny = int(math.ceil((oy1 - oy0) / cell_deg))
    loss_counts = np.zeros((ny, nx), dtype=np.float64)
    total_counts = np.zeros((ny, nx), dtype=np.float64)

    # Tiles needed for overview (100E..110E; split at equator 0.0)
    tiles = []
    if oy0 < 0.0:
        tiles.append((max(ox0, 100.0), oy0, ox1, min(oy1, 0.0), -0.5))
    if oy1 > 0.0:
        tiles.append((max(ox0, 100.0), max(oy0, 0.0), ox1, oy1, 0.5))

    cache = {}
    try:
        for tx0, ty0, tx1, ty1, sample_lat in tiles:
            if tx0 >= tx1 or ty0 >= ty1:
                continue
            ds, _ = open_hansen_dataset(DEFAULT_TILES_DIR, tx0 + 0.1, sample_lat)
            cache[sample_lat] = ds
            # Process in lat strips to keep memory tiny
            step_rows = max(1, int(round(cell_deg / abs(ds.res[1]))))
            y_cur = ty1
            while y_cur > ty0:
                y_bot = max(ty0, y_cur - cell_deg)
                win = from_bounds(tx0, y_bot, tx1, y_cur, ds.transform).round_offsets().round_lengths()
                arr = ds.read(1, window=win)
                if arr.size == 0:
                    y_cur = y_bot
                    continue
                wl, wb, wr, wt = win_bounds(win, ds.transform)
                row_idx = int(math.floor((oy1 - 0.5 * (wb + wt)) / cell_deg))
                row_idx = max(0, min(ny - 1, row_idx))
                loss_mask = (arr >= 21) & (arr <= 25)
                h, w = arr.shape
                px_w = (wr - wl) / w
                col_start = max(0, int(math.floor((wl - ox0) / cell_deg)))
                col_end = min(nx - 1, int(math.floor((wr - ox0) / cell_deg)))
                for c in range(col_start, col_end + 1):
                    cx0 = ox0 + c * cell_deg
                    cx1 = cx0 + cell_deg
                    j0 = max(0, int(math.floor((cx0 - wl) / px_w)))
                    j1 = min(w, int(math.ceil((cx1 - wl) / px_w)))
                    if j1 <= j0:
                        continue
                    sub = loss_mask[:, j0:j1]
                    loss_counts[row_idx, c] += float(sub.sum())
                    total_counts[row_idx, c] += float(sub.size)
                y_cur = y_bot
    finally:
        for ds in cache.values():
            ds.close()

    share = np.divide(loss_counts, total_counts, out=np.zeros_like(loss_counts), where=total_counts > 0)
    rgba = np.zeros((ny, nx, 4), dtype=np.uint8)
    active = share >= min_share
    mid = active & (share < high_share)
    high = share >= high_share
    if np.any(mid):
        rgba[mid] = (138, 138, 138, int(round(0.35 * 255)))
    if np.any(high):
        rgba[high] = (105, 105, 105, int(round(0.60 * 255)))
    extent = (ox0, ox0 + nx * cell_deg, oy1 - ny * cell_deg, oy1)
    n_active = int(active.sum())
    print(f"overview loss grid: {nx}x{ny} cells ({cell_deg} deg), active (>={min_share:.0%}): {n_active} (mid={int(mid.sum())}, high>={high_share:.0%}={int(high.sum())}), max share: {share.max():.2%}")
    return rgba, extent


def _exterior_clip_path(ibounds, shp):
    """Build a matplotlib Path covering ibounds minus the plot interior (nonzero winding rule).
    Handles self-intersecting polygons (plot 5 bowtie) via shapely make_valid (both lobes)."""
    from matplotlib.path import Path as MplPath
    from shapely.geometry.polygon import orient
    from shapely.validation import make_valid

    x0, y0, x1, y1 = ibounds
    # Outer rectangle counter-clockwise (+1)
    verts = [(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)]
    codes = [MplPath.MOVETO, MplPath.LINETO, MplPath.LINETO, MplPath.LINETO, MplPath.CLOSEPOLY]

    clean = shp if shp.is_valid else make_valid(shp)
    geoms = [clean] if clean.geom_type == "Polygon" else list(getattr(clean, "geoms", []))
    for poly in geoms:
        if poly.geom_type != "Polygon" or poly.is_empty:
            continue
        # Inner hole clockwise (-1)
        p_cw = orient(poly, sign=-1.0)
        coords = list(p_cw.exterior.coords)
        verts.extend(coords)
        codes.extend([MplPath.MOVETO] + [MplPath.LINETO] * (len(coords) - 2) + [MplPath.CLOSEPOLY])
    return MplPath(verts, codes)


def _render_paper_clean(mode: str, ov_bounds, land_geoms, forest_geoms, prot_geoms, plots_raw, verdicts) -> None:
    """Clean paper map: aggregated Hansen loss grid, crisp small protected areas,
    consistent solid double-stroke outline, plain plot 5 bowtie, Sumatra locator inset, larger insets."""
    is_wide = mode == "wide"
    col_sea, col_land, col_ledge = "#FFFFFF", "#F2F2F2", "#7A7A7A"
    col_for, col_los, col_prt = "#D9D9D9", "#8A8A8A", "#4F4F4F"
    for_rgba = (217, 217, 217, 235)
    los_rgba = (138, 138, 138, 235)
    vmarker = {"Pass": "o", "Review": "s", "Fail": "^"}

    if is_wide:
        fig = plt.figure(figsize=(7.16, 2.55))
        outer = gridspec.GridSpec(
            2, 2, figure=fig, width_ratios=[1.02, 1.48], height_ratios=[1.0, 0.09],
            wspace=0.10, hspace=0.18, left=0.045, right=0.99, top=0.985, bottom=0.005,
        )
        ax_ov = fig.add_subplot(outer[0, 0])
        ax_leg = fig.add_subplot(outer[1, :])
        insets_gs = gridspec.GridSpecFromSubplotSpec(2, 3, subplot_spec=outer[0, 1], hspace=0.26, wspace=0.08)
        out_pdf, out_prev = OUT_WIDE_PDF, OUT_WIDE_PREVIEW_PNG
    else:
        fig = plt.figure(figsize=(3.5, 5.45))
        outer = gridspec.GridSpec(
            3, 1, figure=fig, height_ratios=[1.22, 0.16, 1.56],
            hspace=0.12, left=0.10, right=0.98, top=0.98, bottom=0.015,
        )
        ax_ov = fig.add_subplot(outer[0])
        ax_leg = fig.add_subplot(outer[1])
        insets_gs = gridspec.GridSpecFromSubplotSpec(3, 2, subplot_spec=outer[2], hspace=0.26, wspace=0.10)
        out_pdf, out_prev = OUT_COL_PDF, OUT_COL_PREVIEW_PNG

    # Overview: forest, aggregated Hansen loss grid (4.4 km cells), protected areas, six plots
    ax_ov.set_facecolor(col_sea)
    ax_ov.add_collection(_geom_patches(land_geoms, facecolor=col_land, edgecolor=col_ledge, linewidths=0.45, zorder=1))
    ax_ov.add_collection(_geom_patches(forest_geoms, facecolor=col_for, edgecolor="none", alpha=0.90, zorder=2))
    loss_rgba, loss_extent = _compute_hansen_loss_grid(ov_bounds, cell_deg=0.04, min_share=0.25, high_share=0.40)
    ax_ov.imshow(loss_rgba, origin="upper", extent=loss_extent, interpolation="none", rasterized=True, zorder=2.5)
    # Draw all protected polygons in the same light-green hatched style (thin 0.35 to 0.42 pt outline, no dark blobs)
    large_prot = [g for g in prot_geoms if g.area >= 0.0041]
    small_prot = [g for g in prot_geoms if g.area < 0.0041]
    if large_prot:
        ax_ov.add_collection(_geom_patches(large_prot, facecolor="none", edgecolor=col_prt, hatch="////", linewidths=0.42, zorder=3))
    if small_prot:
        ax_ov.add_collection(_geom_patches(small_prot, facecolor="#D9D9D9", edgecolor=col_prt, hatch="////", linewidths=0.35, alpha=0.95, zorder=3.1))

    col_marker_offsets = {
        "compliant-000": (-0.12, 0.0),
        "non_compliant-012": (0.20, -0.02),
        "invalid_geometry-052": (0.12, 0.0),
        "protected_or_baseline-061": (-0.22, -0.06),
    }
    label_offsets = {
        "compliant-000": (-0.52, 0.26),
        "non_compliant-012": (0.48, 0.04),
        "boundary_overlap-024": (-0.02, 0.32),
        "adjacent_to_loss-040": (0.04, -0.38),
        "invalid_geometry-052": (0.38, -0.18),
        "protected_or_baseline-061": (-0.58, 0.14),
    }

    for idx, feat in enumerate(plots_raw, start=1):
        pid = feat["properties"]["id"]
        verdict = verdicts[pid]["verdict"]
        shp = shape(feat["geometry"])
        cx, cy = shp.centroid.x, shp.centroid.y
        mdx, mdy = col_marker_offsets.get(pid, (0.0, 0.0))
        mx, my = cx + mdx, cy + mdy
        if mdx or mdy:
            is_ring = pid in ("non_compliant-012", "protected_or_baseline-061")
            ax_ov.plot([cx, mx], [cy, my], color="#222222", lw=0.55, zorder=5)
            ax_ov.plot(cx, cy, marker="o", markersize=2.0 if is_ring else 2.6,
                       markerfacecolor="none" if is_ring else "#111111",
                       markeredgecolor="#111111", markeredgewidth=0.45 if is_ring else 0.65,
                       zorder=5.5)
        ax_ov.plot(
            mx, my, marker=vmarker[verdict], markersize=6.8 if is_wide else 7.0,
            markerfacecolor="#FFFFFF", markeredgecolor="#111111", markeredgewidth=1.4, zorder=6,
        )
        dx, dy = label_offsets.get(pid, (0.1, 0.1))
        ax_ov.annotate(
            f"{idx}", xy=(mx, my), xytext=(cx + dx, cy + dy),
            fontsize=7.2 if is_wide else 7.4, fontweight="normal", color="#111111",
            bbox=dict(boxstyle="round,pad=0.15", fc="white", ec="#111111", lw=0.6, alpha=0.96),
            arrowprops=dict(arrowstyle="-", color="#222222", lw=0.55, shrinkA=0, shrinkB=2.5),
            zorder=7,
        )

    ax_ov.set_xlim(ov_bounds[0], ov_bounds[2])
    ax_ov.set_ylim(ov_bounds[1], ov_bounds[3])
    ax_ov.set_aspect("equal", adjustable="box")
    ax_ov.spines["top"].set_visible(False)
    ax_ov.spines["right"].set_visible(False)
    for sp in ("left", "bottom"):
        ax_ov.spines[sp].set_linewidth(0.4)
        ax_ov.spines[sp].set_color("#666666")
    ax_ov.set_xticks([100, 102, 104])
    ax_ov.set_xticklabels(["100°E", "102°E", "104°E"])
    ax_ov.set_yticks([-1, 0, 1, 2])
    ax_ov.set_yticklabels(["1°S", "0°", "1°N", "2°N"])
    ax_ov.tick_params(width=0.4, length=2.2, colors="#444444", labelsize=6.8)
    ax_ov.annotate(
        "N", xy=(0.94, 0.94), xytext=(0.94, 0.82),
        xycoords="axes fraction", textcoords="axes fraction",
        ha="center", va="center", fontsize=6.8, fontweight="normal",
        arrowprops=dict(arrowstyle="-|>", lw=0.65, color="#333333"), zorder=8,
    )
    sx0, sy0 = 100.12, -1.22
    ax_ov.plot([sx0, sx0 + 0.45], [sy0, sy0], color="#222222", lw=1.2, zorder=8)
    ax_ov.text(sx0 + 0.225, sy0 + 0.04, "50 km", ha="center", va="bottom", fontsize=6.4, zorder=8)
    _add_sumatra_locator(ax_ov, ov_bounds)

    # Legend (separate clean row, zero overlap)
    handles = [
        Patch(facecolor=col_for, edgecolor="#8A8A8A", linewidth=0.4, label="2020 forest (JRC)"),
        Patch(facecolor=col_los, edgecolor="none", alpha=0.72, label="Loss 2021 to 2025 (Hansen)"),
        Patch(facecolor="none", edgecolor=col_prt, hatch="////", label="Protected area (OSM)"),
        Line2D([0], [0], marker="o", ls="none", mfc="#FFFFFF", mec="#111111", mew=1.2, ms=5.2, label="Pass (1)"),
        Line2D([0], [0], marker="s", ls="none", mfc="#FFFFFF", mec="#111111", mew=1.2, ms=5.0, label="Review (4)"),
        Line2D([0], [0], marker="^", ls="none", mfc="#FFFFFF", mec="#111111", mew=1.2, ms=5.4, label="Fail (1)"),
    ]
    ax_leg.axis("off")
    ax_leg.legend(
        handles=handles, loc="center", bbox_to_anchor=(0.5, 0.50), frameon=False,
        ncol=6 if is_wide else 3, fontsize=6.2 if is_wide else 6.1,
        handlelength=1.1, columnspacing=0.8, labelspacing=0.35,
    )

    # Insets (solid bold outline + white halo on ALL plots; plain ground for plot 5)
    inset_labels = {
        "compliant-000": "All clear",
        "non_compliant-012": "Loss outside forest",
        "boundary_overlap-024": "Loss outside forest",
        "adjacent_to_loss-040": "Loss outside forest",
        "invalid_geometry-052": "Invalid polygon",
        "protected_or_baseline-061": "Protected area",
    }
    pad_deg = 0.0036
    jrc_cache, hansen_cache = {}, {}
    try:
        for idx, feat in enumerate(plots_raw):
            pid = feat["properties"]["id"]
            verdict = verdicts[pid]["verdict"]
            shp = shape(feat["geometry"])
            cx, cy = shp.centroid.x, shp.centroid.y
            ibounds = (cx - pad_deg, cy - pad_deg, cx + pad_deg, cy + pad_deg)
            ibox = box(*ibounds)

            row, col = (idx // 3, idx % 3) if is_wide else (idx // 2, idx % 2)
            ax = fig.add_subplot(insets_gs[row, col])

            # Render real layers at true location for ALL six insets (including plot 5)
            ax.set_facecolor(col_land)
            jrc_key = "N" if cy >= 0 else "S"
            if jrc_key not in jrc_cache:
                jrc_cache[jrc_key] = open_jrc_dataset(DEFAULT_TILES_DIR, cy)[0]
            jrc_ds = jrc_cache[jrc_key]
            jrc_win = from_bounds(*ibounds, jrc_ds.transform).round_offsets().round_lengths()
            jrc_arr = jrc_ds.read(1, window=jrc_win)
            jl, jb, jr, jt = win_bounds(jrc_win, jrc_ds.transform)
            jrc_rgba = np.zeros((jrc_arr.shape[0], jrc_arr.shape[1], 4), dtype=np.uint8)
            jrc_rgba[jrc_arr == 1] = for_rgba
            ax.imshow(jrc_rgba, origin="upper", extent=(jl, jr, jb, jt), interpolation="none", rasterized=True, zorder=1)

            p_sub = [g.intersection(ibox) for g in prot_geoms if g.intersects(ibox)]
            if p_sub:
                ax.add_collection(_geom_patches(p_sub, facecolor="none", edgecolor=col_prt, hatch="////", linewidths=0.4, zorder=2))

            h_key = hansen_tile_name(cx, cy)
            if h_key not in hansen_cache:
                hansen_cache[h_key] = open_hansen_dataset(DEFAULT_TILES_DIR, cx, cy)[0]
            han_ds = hansen_cache[h_key]
            han_win = from_bounds(*ibounds, han_ds.transform).round_offsets().round_lengths()
            han_arr = han_ds.read(1, window=han_win)
            hl, hb, hr, ht = win_bounds(han_win, han_ds.transform)
            han_rgba = np.zeros((han_arr.shape[0], han_arr.shape[1], 4), dtype=np.uint8)
            han_rgba[(han_arr >= 21) & (han_arr <= 25)] = los_rgba
            ax.imshow(han_rgba, origin="upper", extent=(hl, hr, hb, ht), interpolation="none", rasterized=True, zorder=3)

            # High-contrast double stroke clipped strictly OUTSIDE the polygon on ALL six insets,
            # so 100% of every plot interior shows unobstructed true pixels (e.g. inset 4 west edge loss)
            if shp.geom_type == "Polygon":
                from matplotlib.patches import PathPatch
                ext_clip = PathPatch(_exterior_clip_path(ibounds, shp), transform=ax.transData,
                                     facecolor="none", edgecolor="none")
                ax.add_patch(ext_clip)
                ring_xy = list(shp.exterior.coords[:-1])
                p_white = MplPolygon(ring_xy, closed=True, facecolor="none", edgecolor="#FFFFFF",
                                     linewidth=4.6, joinstyle="round", zorder=4)
                p_black = MplPolygon(ring_xy, closed=True, facecolor="none", edgecolor="#000000",
                                     linewidth=2.2, joinstyle="round", zorder=5)
                p_white.set_clip_path(ext_clip)
                p_black.set_clip_path(ext_clip)
                ax.add_patch(p_white)
                ax.add_patch(p_black)
            elif shp.geom_type == "Point":
                ax.plot(shp.x, shp.y, marker=vmarker[verdict], color="#111111", ms=5, zorder=5)

            ax.set_xlim(ibounds[0], ibounds[2])
            ax.set_ylim(ibounds[1], ibounds[3])
            ax.set_aspect(1.0 / math.cos(math.radians(cy)), adjustable="box")
            ax.set_xticks([])
            ax.set_yticks([])
            for sp in ax.spines.values():
                sp.set_linewidth(0.45)
                sp.set_color("#666666")
            ax.set_title(f"{idx + 1}. {inset_labels[pid]} ({verdict})", fontsize=6.6 if is_wide else 6.9, pad=2.5)
            if idx == 0:
                _draw_inset_scalebar(ax, ibounds)
    finally:
        for ds in jrc_cache.values():
            ds.close()
        for ds in hansen_cache.values():
            ds.close()

    out_pdf.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_pdf, bbox_inches="tight", pad_inches=0.015)
    plt.close(fig)
    subprocess.run(
        ["pdftoppm", "-png", "-r", "300", "-singlefile", str(out_pdf), str(out_prev.with_suffix(""))],
        check=True,
    )
    print(f"wrote {out_pdf}, {out_prev}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--single-column", action="store_true", help="Generate clean 3.5 in stacked single-column fig-geomap-col.pdf")
    parser.add_argument("--double-column", action="store_true", help="Generate clean 7.16 in wide double-column fig-geomap-wide.pdf")
    args = parser.parse_args()

    ov_bounds = (99.9, -1.35, 104.1, 2.25)
    ov_box = box(*ov_bounds)

    land_geoms = _load_geoms(LAYERS_DIR / "layer_supported_region_idn.geojson", ov_box)
    forest_geoms = _load_geoms(LAYERS_DIR / "layer_forest_baseline.geojson", ov_box)
    prot_geoms = _load_geoms(LAYERS_DIR / "layer_protected.geojson", ov_box)

    plots_raw = json.loads(PLOTS_PATH.read_text(encoding="utf-8"))["features"]
    verdicts = {
        r["plot_id"]: r
        for r in csv.DictReader(VERDICTS_PATH.open(encoding="utf-8"))
    }

    if args.single_column or args.double_column:
        _render_paper_clean(
            "wide" if args.double_column else "single",
            ov_bounds, land_geoms, forest_geoms, prot_geoms, plots_raw, verdicts,
        )
        return

    loss_geoms = _load_geoms(LAYERS_DIR / "layer_loss.geojson", ov_box)

    fig = plt.figure(figsize=(3.5, 5.75) if args.single_column else (7.16, 3.85))
    if args.single_column:
        outer = gridspec.GridSpec(
            3, 1, figure=fig, height_ratios=[1.22, 0.24, 1.56], hspace=0.14,
            left=0.10, right=0.98, top=0.98, bottom=0.015
        )
    else:
        outer = gridspec.GridSpec(
            1, 2, figure=fig, width_ratios=[1.22, 1.0], wspace=0.14,
            left=0.055, right=0.985, top=0.935, bottom=0.105
        )

    # ---------------- Left / Top: Riau overview ----------------
    ax_ov = fig.add_subplot(outer[0])
    if args.single_column:
        col_sea, col_land, col_ledge = "#FFFFFF", "#F2F2F2", "#7A7A7A"
        col_for, col_los, col_prt = "#D9D9D9", "#8A8A8A", "#4F4F4F"
        for_rgba = (217, 217, 217, 235)
        los_rgba = (138, 138, 138, 235)
        vstyle = {
            "Pass": {"color": "#111111", "ls": "-", "marker": "o", "lw": 1.6},
            "Review": {"color": "#111111", "ls": "--", "marker": "s", "lw": 1.6},
            "Fail": {"color": "#111111", "ls": ":", "marker": "^", "lw": 1.8},
        }
    else:
        col_sea, col_land, col_ledge = "#FFFFFF", COL_LAND, COL_LAND_EDGE
        col_for, col_los, col_prt = COL_FOREST, COL_LOSS, COL_PROT
        for_rgba = (217, 217, 217, 230)
        los_rgba = (138, 138, 138, 220)
        vstyle = VERDICT_STYLE

    ax_ov.set_facecolor(col_sea)
    ax_ov.add_collection(_geom_patches(land_geoms, facecolor=col_land, edgecolor=col_ledge, linewidths=0.45 if args.single_column else 0.35, zorder=1))
    ax_ov.add_collection(_geom_patches(forest_geoms, facecolor=col_for, edgecolor="none", alpha=0.90, zorder=2))
    ax_ov.add_collection(_geom_patches(prot_geoms, facecolor="none", edgecolor=col_prt, hatch="////", linewidths=0.42 if args.single_column else 0.40, zorder=3))
    ax_ov.add_collection(_geom_patches(loss_geoms, facecolor=col_los, edgecolor="none", alpha=0.90, zorder=4))

    if args.single_column:
        label_offsets = {
            "compliant-000": (-0.50, 0.24),
            "non_compliant-012": (0.30, 0.08),
            "boundary_overlap-024": (-0.02, 0.32),
            "adjacent_to_loss-040": (0.04, -0.38),
            "invalid_geometry-052": (0.36, -0.18),
            "protected_or_baseline-061": (-0.44, 0.22),
        }
    else:
        label_offsets = {
            "compliant-000": (-0.28, 0.12),
            "non_compliant-012": (0.14, 0.05),
            "boundary_overlap-024": (-0.32, -0.18),
            "adjacent_to_loss-040": (0.12, -0.16),
            "invalid_geometry-052": (0.14, 0.04),
            "protected_or_baseline-061": (-0.32, 0.12),
        }

    col_marker_offsets = {
        "compliant-000": (-0.11, 0.0),
        "invalid_geometry-052": (0.11, 0.0),
    }

    for idx, feat in enumerate(plots_raw, start=1):
        pid = feat["properties"]["id"]
        verdict = verdicts[pid]["verdict"]
        st = vstyle[verdict]
        shp = shape(feat["geometry"])
        cx, cy = shp.centroid.x, shp.centroid.y
        mx, my = cx, cy
        if args.single_column:
            mdx, mdy = col_marker_offsets.get(pid, (0.0, 0.0))
            mx, my = cx + mdx, cy + mdy
            if mdx or mdy:
                ax_ov.plot([cx, mx], [cy, my], color="#222222", lw=0.55, zorder=5)
                ax_ov.plot(cx, cy, marker=".", markersize=2.6, color="#111111", zorder=5)
            ax_ov.plot(
                mx, my, marker=st["marker"], markersize=7.0,
                markerfacecolor="#FFFFFF", markeredgecolor="#111111", markeredgewidth=1.45, zorder=6
            )
        else:
            ax_ov.plot(
                cx, cy, marker=st["marker"], markersize=5.2,
                color=st["color"], markeredgecolor="#FFFFFF", markeredgewidth=0.6, zorder=6
            )
        dx, dy = label_offsets.get(pid, (0.1, 0.1))
        ax_ov.annotate(
            f"{idx}", xy=(mx, my), xytext=(cx + dx, cy + dy),
            fontsize=7.4 if args.single_column else 7.0, fontweight="normal", color="#111111",
            bbox=dict(boxstyle="round,pad=0.16", fc="white", ec="#111111" if args.single_column else st["color"], lw=0.65 if args.single_column else 0.6, alpha=0.96),
            arrowprops=dict(arrowstyle="-", color="#222222", lw=0.6 if args.single_column else 0.4, shrinkA=0, shrinkB=2.5),
            zorder=7,
        )

    ax_ov.set_xlim(ov_bounds[0], ov_bounds[2])
    ax_ov.set_ylim(ov_bounds[1], ov_bounds[3])
    ax_ov.set_aspect("equal", adjustable="box")
    if not args.single_column:
        ax_ov.set_title("Riau overview and six synthetic test plots", pad=4)
    if args.single_column:
        ax_ov.spines["top"].set_visible(False)
        ax_ov.spines["right"].set_visible(False)
        for sp in ("left", "bottom"):
            ax_ov.spines[sp].set_linewidth(0.4)
            ax_ov.spines[sp].set_color("#666666")
        ax_ov.set_xticks([100, 102, 104])
        ax_ov.set_xticklabels(["100°E", "102°E", "104°E"])
        ax_ov.set_yticks([-1, 0, 1, 2])
        ax_ov.set_yticklabels(["1°S", "0°", "1°N", "2°N"])
        ax_ov.tick_params(width=0.4, length=2.2, colors="#444444")
    else:
        ax_ov.set_xticks([100, 101, 102, 103, 104])
        ax_ov.set_xticklabels(["100°E", "101°E", "102°E", "103°E", "104°E"])
        ax_ov.set_yticks([-1, 0, 1, 2])
        ax_ov.set_yticklabels(["1°S", "0°", "1°N", "2°N"])

    # North arrow (top-right of overview)
    ax_ov.annotate(
        "N", xy=(0.94, 0.94), xytext=(0.94, 0.84),
        xycoords="axes fraction", textcoords="axes fraction",
        ha="center", va="center", fontsize=7.0 if args.single_column else 7.5, fontweight="normal",
        arrowprops=dict(arrowstyle="-|>", lw=0.6 if args.single_column else 0.8, color="#333333"),
        zorder=8,
    )

    # Scale bar ~50 km (~0.45 deg lon at equator)
    sx0, sy0 = 100.12, -1.22
    ax_ov.plot([sx0, sx0 + 0.45], [sy0, sy0], color="#222222", lw=1.2 if args.single_column else 1.6, zorder=8)
    ax_ov.text(sx0 + 0.225, sy0 + 0.04, "50 km", ha="center", va="bottom", fontsize=6.5, zorder=8)

    # Legend: dedicated row below overview for single-column, inside map for double-column
    if args.single_column:
        handles = [
            Patch(facecolor=col_for, edgecolor="#8A8A8A", linewidth=0.4, label="JRC 2020 forest"),
            Patch(facecolor=col_los, edgecolor="none", label="Hansen loss 2021 to 2025"),
            Patch(facecolor="none", edgecolor=col_prt, hatch="////", label="OSM protected"),
            Line2D([0], [0], marker="o", ls="none", mfc="#FFFFFF", mec="#111111", mew=1.2, ms=5.4, label="Pass (1)"),
            Line2D([0], [0], marker="s", ls="none", mfc="#FFFFFF", mec="#111111", mew=1.2, ms=5.2, label="Review (4)"),
            Line2D([0], [0], marker="^", ls="none", mfc="#FFFFFF", mec="#111111", mew=1.2, ms=5.5, label="Fail (1)"),
        ]
        ax_leg = fig.add_subplot(outer[1])
        ax_leg.axis("off")
        ax_leg.legend(
            handles=handles, loc="center",
            frameon=False, ncol=3, fontsize=6.4,
            handlelength=1.2, columnspacing=0.9, labelspacing=0.4,
        )
    else:
        handles = [
            Patch(facecolor=col_for, edgecolor="none", label="JRC 2020 forest"),
            Patch(facecolor=col_los, edgecolor="none", label="Hansen loss 2021 to 2025"),
            Patch(facecolor="none", edgecolor=col_prt, hatch="////", label="OSM protected"),
            Line2D([0], [0], marker="o", color=vstyle["Pass"]["color"], ls="-", ms=4.2, lw=1.1, label="Pass (1)"),
            Line2D([0], [0], marker="s", color=vstyle["Review"]["color"], ls="--", ms=4.2, lw=1.1, label="Review (4)"),
            Line2D([0], [0], marker="^", color=vstyle["Fail"]["color"], ls=":", ms=4.2, lw=1.3, label="Fail (1)"),
        ]
        ax_ov.legend(
            handles=handles, loc="lower left", bbox_to_anchor=(0.01, 0.14),
            frameon=True, facecolor="white", framealpha=0.92, edgecolor="#CCCCCC",
            ncol=2, fontsize=6.4, handlelength=1.2, columnspacing=0.6,
            borderpad=0.32, labelspacing=0.22,
        )

    # ---------------- Right / Bottom: 2x3 zoomed insets ----------------
    insets_gs = gridspec.GridSpecFromSubplotSpec(
        3, 2, subplot_spec=outer[2] if args.single_column else outer[1],
        hspace=0.26 if args.single_column else 0.32,
        wspace=0.10 if args.single_column else 0.12,
    )
    inset_labels = {
        "compliant-000": "Compliant",
        "non_compliant-012": "Non compliant",
        "boundary_overlap-024": "Boundary overlap",
        "adjacent_to_loss-040": "Adjacent to loss",
        "invalid_geometry-052": "Invalid geometry",
        "protected_or_baseline-061": "Protected or baseline",
    }
    pad_deg = 0.0038 if args.single_column else 0.0045
    jrc_cache = {}
    hansen_cache = {}

    try:
        for idx, feat in enumerate(plots_raw):
            pid = feat["properties"]["id"]
            verdict = verdicts[pid]["verdict"]
            st = vstyle[verdict]
            shp = shape(feat["geometry"])
            cx, cy = shp.centroid.x, shp.centroid.y
            ibounds = (cx - pad_deg, cy - pad_deg, cx + pad_deg, cy + pad_deg)
            ibox = box(*ibounds)

            ax = fig.add_subplot(insets_gs[idx // 2, idx % 2])
            ax.set_facecolor(col_land)

            # Native 10 m JRC GFC2020 v4 forest mask (Map == 1)
            jrc_key = "N" if cy >= 0 else "S"
            if jrc_key not in jrc_cache:
                jrc_cache[jrc_key] = open_jrc_dataset(DEFAULT_TILES_DIR, cy)[0]
            jrc_ds = jrc_cache[jrc_key]
            jrc_win = from_bounds(*ibounds, jrc_ds.transform).round_offsets().round_lengths()
            jrc_arr = jrc_ds.read(1, window=jrc_win)
            jl, jb, jr, jt = win_bounds(jrc_win, jrc_ds.transform)
            jrc_rgba = np.zeros((jrc_arr.shape[0], jrc_arr.shape[1], 4), dtype=np.uint8)
            jrc_rgba[jrc_arr == 1] = for_rgba
            ax.imshow(
                jrc_rgba, origin="upper", extent=(jl, jr, jb, jt),
                interpolation="none", rasterized=True, zorder=1,
            )

            # OSM protected areas (vector)
            p_sub = [g.intersection(ibox) for g in prot_geoms if g.intersects(ibox)]
            if p_sub:
                ax.add_collection(_geom_patches(p_sub, facecolor="none", edgecolor=col_prt, hatch="////", linewidths=0.4, zorder=2))

            # Native 30 m Hansen GFC-2025-v1.13 lossyear (2021 to 2025 -> values 21..25)
            h_key = hansen_tile_name(cx, cy)
            if h_key not in hansen_cache:
                hansen_cache[h_key] = open_hansen_dataset(DEFAULT_TILES_DIR, cx, cy)[0]
            han_ds = hansen_cache[h_key]
            han_win = from_bounds(*ibounds, han_ds.transform).round_offsets().round_lengths()
            han_arr = han_ds.read(1, window=han_win)
            hl, hb, hr, ht = win_bounds(han_win, han_ds.transform)
            han_rgba = np.zeros((han_arr.shape[0], han_arr.shape[1], 4), dtype=np.uint8)
            han_rgba[(han_arr >= 21) & (han_arr <= 25)] = los_rgba
            ax.imshow(
                han_rgba, origin="upper", extent=(hl, hr, hb, ht),
                interpolation="none", rasterized=True, zorder=3,
            )

            print(f"inset {idx + 1} ({pid}): jrc={jrc_arr.shape}, hansen={han_arr.shape}")

            # Plot outline (render exterior ring cleanly even for self-intersecting bowtie)
            if shp.geom_type == "Polygon":
                xs, ys = shp.exterior.xy
                if args.single_column:
                    ax.plot(xs, ys, color="#FFFFFF", linestyle="-", linewidth=st["lw"] + 1.0, zorder=4)
                ax.plot(xs, ys, color=st["color"], linestyle=st["ls"], linewidth=st["lw"], zorder=5)
            elif shp.geom_type == "Point":
                ax.plot(shp.x, shp.y, marker=st["marker"], color=st["color"], ms=5, zorder=5)

            ax.set_xlim(ibounds[0], ibounds[2])
            ax.set_ylim(ibounds[1], ibounds[3])
            ax.set_aspect(1.0 / math.cos(math.radians(cy)), adjustable="box")
            ax.set_xticks([])
            ax.set_yticks([])
            if args.single_column:
                for sp in ax.spines.values():
                    sp.set_linewidth(0.4)
                    sp.set_color("#666666")

            ax.set_title(f"{idx + 1}. {inset_labels[pid]} ({verdict})", fontsize=7.0, pad=2.5)

            # Tiny 200 m scale bar (~0.0018 deg) in bottom-left of first inset
            if idx == 0:
                _draw_inset_scalebar(ax, ibounds)
    finally:
        for ds in jrc_cache.values():
            ds.close()
        for ds in hansen_cache.values():
            ds.close()

    if args.single_column:
        OUT_COL_PDF.parent.mkdir(parents=True, exist_ok=True)
        fig.savefig(OUT_COL_PDF, bbox_inches="tight", pad_inches=0.04)
        plt.close(fig)
        subprocess.run(
            ["pdftoppm", "-png", "-r", "300", "-singlefile", str(OUT_COL_PDF), str(OUT_COL_PREVIEW_PNG.with_suffix(""))],
            check=True,
        )
        print(f"wrote {OUT_COL_PDF}, {OUT_COL_PREVIEW_PNG}")
        return

    fig.text(
        0.5, 0.015,
        "Plots are synthetic test shapes, not real farms. Insets 1 to 6 share the 200 m scale. Sources: JRC GFC2020 v4, Hansen et al. (CC BY 4.0), © OpenStreetMap contributors (ODbL 1.0), Natural Earth.",
        ha="center", va="bottom", fontsize=6.8,
    )

    _export_outputs(fig, OUT_PDF, OUT_DOCS_PNG, OUT_PREVIEW_PNG)

    if REAL_PLOTS_PATH.exists() and REAL_VERDICTS_PATH.exists():
        # Reopen fresh caches if closed above
        jrc_c2 = {}
        han_c2 = {}
        try:
            _render_real_figure(
                ov_bounds, land_geoms, forest_geoms, prot_geoms, loss_geoms,
                jrc_c2, han_c2
            )
        finally:
            for ds in jrc_c2.values():
                ds.close()
            for ds in han_c2.values():
                ds.close()


if __name__ == "__main__":
    main()
