#!/usr/bin/env python3
"""In-repo EUDR geospatial verifier for palm oil plot polygons and points.

Evaluates Regulation (EU) 2023/1115 (EUDR) rules directly against real datasets:
  1. Article 9(1)(d) geolocation & geometry validity:
     - Valid WGS84 coordinates with at least 6 decimal places.
     - Point geometry is allowed for plots <= 4.0 ha; plots > 4.0 ha require a Polygon
       or MultiPolygon (a Point for a plot > 4.0 ha is an unsigned Fail).
     - Polygons must be closed, non-self-intersecting, and >= 0.01 ha.
  2. Article 2(1)/2(3)/2(4) deforestation-free cutoff check:
     - JRC GFC2020 v4 forest mask at 31 Dec 2020 (Map == 1, 10 m)
     - Hansen GFC-2025-v1.13 tree-cover loss (lossyear >= 21, i.e. 2021-2025, 30 m)
     - EUDR deforestation = pixels inside plot where JRC_2020 == 1 AND Hansen lossyear >= 21.
  3. Protected area screen:
     - OpenStreetMap protected areas (script/layer_protected.geojson, ODbL 1.0):
       any intersection routes to Review (unless already Fail from deforestation).

Usage:
  python3 script/eudr_verifier.py [output.json]
  EUDR_PLOTS=... EUDR_TILES_DIR=... python3 script/eudr_verifier.py --out output.json
"""

from __future__ import annotations

import argparse
import json
import math
import os
import sys
from pathlib import Path

import numpy as np
import rasterio
from Crypto.Hash import keccak
from pyproj import Geod
from rasterio.features import geometry_mask
from rasterio.warp import Resampling, reproject
from shapely.geometry import Point, shape
from shapely.prepared import prep
from shapely.validation import explain_validity

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_PLOTS = ROOT / "script/plots.geojson"
DEFAULT_PROTECTED = ROOT / "script/layer_protected.geojson"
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

RULESET_ID = (
    "EUDR-2023-1115-ART2-ART9-V3"
    "+JRC:GFC2020-V4(doi:10.2905/JRC.3KATEH8)"
    "+HANSEN:GFC-2025-v1.13(lossyear>=2021)"
    "+OSM:PROTECTED(ODbL-1.0)"
)
DATASET_EPOCH = 1
MIN_AREA_HA = 0.01  # internal minimum polygon area setting (ha)
ART9_POLYGON_THRESHOLD_HA = 4.0  # EUDR Art. 9(1)(d) polygon threshold (ha)
ART9_MIN_DECIMALS = 6  # EUDR Art. 2(28) coordinate decimal precision

GEOD = Geod(ellps="WGS84")


def keccak256_hex(text: str) -> str:
    digest = keccak.new(digest_bits=256)
    digest.update(text.encode("utf-8"))
    return "0x" + digest.hexdigest()


def _coord_decimals(val: float) -> int:
    text = f"{val}"
    if "e" in text or "E" in text:
        text = f"{val:.10f}".rstrip("0")
    if "." not in text:
        return 0
    return len(text.split(".", 1)[1])


def _iter_coords(coords):
    if not coords:
        return
    if isinstance(coords[0], (int, float)):
        yield coords
    else:
        for item in coords:
            yield from _iter_coords(item)


def check_six_decimals(geometry: dict) -> bool:
    """Return True if coordinates meet EUDR Article 9 six-decimal precision.

    JSON strips trailing zeros from numeric floats (e.g. -1.026120 becomes -1.02612),
    so we require at least one coordinate with >= 6 decimal digits and no coordinate
    with < 5 decimal digits.
    """
    decs = [_coord_decimals(v) for pt in _iter_coords(geometry.get("coordinates")) for v in pt[:2]]
    if not decs:
        return False
    return max(decs) >= ART9_MIN_DECIMALS and all(d >= ART9_MIN_DECIMALS - 1 for d in decs)


def hansen_tile_name(lon: float, lat: float) -> str:
    lat_deg = (math.floor(lat / 10.0) + 1) * 10
    lat_hemi = "N" if lat_deg >= 0 else "S"
    lon_deg = math.floor(lon / 10.0) * 10
    lon_hemi = "E" if lon_deg >= 0 else "W"
    return f"{abs(lat_deg):02d}{lat_hemi}_{abs(lon_deg):03d}{lon_hemi}"


def hansen_tiles_for_bounds(minx: float, miny: float, maxx: float, maxy: float) -> list[str]:
    """Return every 10x10 degree Hansen tile intersecting the bounding box."""
    eps = 1e-12
    lon_start = math.floor(minx / 10.0) * 10
    lon_end = math.floor(max(minx, maxx - eps) / 10.0) * 10
    lat_start = math.floor(miny / 10.0) * 10
    lat_end = math.floor(max(miny, maxy - eps) / 10.0) * 10
    tiles = []
    for lat_base in range(lat_start, lat_end + 10, 10):
        for lon_base in range(lon_start, lon_end + 10, 10):
            tiles.append(hansen_tile_name(lon_base + 0.5, lat_base + 0.5))
    return tiles


def open_jrc_dataset(tiles_dir: Path, lat: float):
    local_name = "JRC_GFC2020_V4_N10_E100.tif" if lat >= 0 else "JRC_GFC2020_V4_N0_E100.tif"
    local_path = tiles_dir / local_name
    source = str(local_path) if local_path.exists() else JRC_COG_URL
    try:
        return rasterio.open(source), source
    except Exception as exc:
        raise RuntimeError(f"Failed to open JRC GFC2020 v4 dataset ({source}): {exc}") from exc


def open_hansen_dataset(tiles_dir: Path, lon: float, lat: float):
    tile = hansen_tile_name(lon, lat)
    filename = f"Hansen_GFC-2025-v1.13_lossyear_{tile}.tif"
    local_path = tiles_dir / filename
    source = str(local_path) if local_path.exists() else f"{HANSEN_BASE_URL}/{filename}"
    try:
        return rasterio.open(source), source
    except Exception as exc:
        raise RuntimeError(f"Failed to open Hansen GFC-2025-v1.13 tile ({source}): {exc}") from exc


def load_protected_layers(protected_path: Path) -> list[tuple[str, object]]:
    if not protected_path.exists():
        raise RuntimeError(f"Missing OSM protected areas file: {protected_path}")
    data = json.loads(protected_path.read_text(encoding="utf-8"))
    out = []
    for feat in data.get("features", []):
        geom = feat.get("geometry")
        if not geom:
            continue
        shp = shape(geom)
        name = feat.get("properties", {}).get("name") or feat.get("id") or "OSM protected area"
        out.append((name, prep(shp)))
    return out


def check_article9_geometry(geometry: dict, declared_area_ha: float | None = None) -> tuple[bool, list[dict], float | None]:
    if not geometry or "type" not in geometry or "coordinates" not in geometry:
        return False, [{"code": "missing_geometry", "messageEn": "Missing plot geometry."}], None

    geom_type = geometry["type"]
    if geom_type not in ("Polygon", "MultiPolygon", "Point"):
        return False, [{
            "code": "unsupported_geometry_type",
            "messageEn": f"Unsupported geometry type for EUDR Article 9: {geom_type}.",
        }], None

    try:
        shp = shape(geometry)
    except Exception as exc:
        return False, [{"code": "invalid_geometry", "messageEn": f"Invalid geometry: {exc}"}], None

    minx, miny, maxx, maxy = shp.bounds
    if not (-180.0 <= minx <= 180.0 and -180.0 <= maxx <= 180.0 and -90.0 <= miny <= 90.0 and -90.0 <= maxy <= 90.0):
        return False, [{
            "code": "coordinate_out_of_range",
            "messageEn": "Coordinates outside WGS84 bounds.",
        }], None

    if not check_six_decimals(geometry):
        return False, [{
            "code": "insufficient_coordinate_precision",
            "messageEn": f"EUDR Article 9 requires coordinates with at least {ART9_MIN_DECIMALS} decimal places.",
        }], None

    if not shp.is_valid:
        detail = explain_validity(shp)
        code = "self_intersection" if "Self-intersection" in detail or "Ring Self-intersection" in detail else "invalid_geometry"
        return False, [{
            "code": code,
            "messageEn": f"Article 9 geometry invalid ({detail}).",
            "inputs": {"detail": detail},
        }], None

    if geom_type == "Point":
        area_ha = float(declared_area_ha) if declared_area_ha is not None else 0.0
        if area_ha > ART9_POLYGON_THRESHOLD_HA:
            return False, [{
                "code": "art9_polygon_required",
                "messageEn": f"EUDR Article 9(1)(d) requires a polygon for plots > {ART9_POLYGON_THRESHOLD_HA} ha (got Point with {area_ha:.2f} ha).",
            }], area_ha
        return True, [], area_ha

    area_ha = abs(GEOD.geometry_area_perimeter(shp)[0]) / 10000.0
    if area_ha < MIN_AREA_HA:
        return False, [{
            "code": "area_too_small",
            "messageEn": f"Plot area {area_ha:.4f} ha is below {MIN_AREA_HA} ha minimum.",
        }], area_ha

    return True, [], area_ha


def evaluate_plot(
    feature: dict,
    tiles_dir: Path,
    protected_layers: list[tuple[str, object]],
    jrc_cache: dict,
    hansen_cache: dict,
) -> dict:
    props = feature.get("properties") or {}
    plot_id = feature.get("id") or props.get("id")
    category = props.get("category")
    declared_area_ha = props.get("area_ha")
    geometry = feature.get("geometry")
    ruleset_epoch = keccak256_hex(RULESET_ID)

    valid, geo_reasons, area_ha = check_article9_geometry(geometry, declared_area_ha=declared_area_ha)
    if not valid:
        return {
            "plot_id": plot_id,
            "category": category,
            "verdict": "Fail",
            "status": "rejected",
            "reason_codes": [r["code"] for r in geo_reasons],
            "reason": geo_reasons[0]["messageEn"],
            "reasons": geo_reasons,
            "invalid_geometry": True,
            "plot_ha": round(area_ha, 4) if area_ha is not None else None,
            "art9_polygon_required": None,
            "jrc_forest_2020_ha": None,
            "hansen_loss_post2020_ha": None,
            "eudr_deforestation_ha": None,
            "eudr_deforestation_pct": None,
            "protected_area_hit": None,
            "loss_years": [],
            "ruleset_id": RULESET_ID,
            "ruleset_epoch": ruleset_epoch,
            "dataset_epoch": DATASET_EPOCH,
        }

    shp = shape(geometry)
    minx, miny, maxx, maxy = shp.bounds
    is_point = geometry["type"] == "Point"
    art9_polygon_required = area_ha > ART9_POLYGON_THRESHOLD_HA

    jrc_key = "N10" if miny >= 0 else "N0"
    if jrc_key not in jrc_cache:
        jrc_cache[jrc_key] = open_jrc_dataset(tiles_dir, miny)
    jrc_ds, jrc_src = jrc_cache[jrc_key]

    h_tiles = hansen_tiles_for_bounds(minx, miny, maxx, maxy)
    h_sources = []
    for h_tile in h_tiles:
        if h_tile not in hansen_cache:
            lat_num = int(h_tile[:2]) * (1 if h_tile[2] == "N" else -1) - 5
            lon_num = int(h_tile[4:7]) * (1 if h_tile[7] == "E" else -1) + 5
            hansen_cache[h_tile] = open_hansen_dataset(tiles_dir, lon_num, lat_num)
        h_sources.append(hansen_cache[h_tile])
    h_src = ", ".join(src for _, src in h_sources)

    if is_point:
        row, col = jrc_ds.index(minx, miny)
        jrc_win = rasterio.windows.Window(col, row, 1, 1)
        jrc_arr = jrc_ds.read(1, window=jrc_win)
        jrc_tr = jrc_ds.window_transform(jrc_win)
        mask = np.ones((1, 1), dtype=bool)
    else:
        jrc_win = rasterio.windows.from_bounds(minx, miny, maxx, maxy, jrc_ds.transform).round_offsets().round_lengths()
        jrc_arr = jrc_ds.read(1, window=jrc_win)
        jrc_tr = jrc_ds.window_transform(jrc_win)
        mask = geometry_mask([geometry], out_shape=jrc_arr.shape, transform=jrc_tr, invert=True, all_touched=False)

    total_pix = int(mask.sum())
    if total_pix == 0:
        raise RuntimeError(f"Plot {plot_id} covered 0 pixels at 10 m JRC grid")

    hansen_on_jrc = np.zeros(jrc_arr.shape, dtype=np.uint8)
    for h_ds, _ in h_sources:
        tile_buf = np.zeros(jrc_arr.shape, dtype=np.uint8)
        reproject(
            source=rasterio.band(h_ds, 1),
            destination=tile_buf,
            src_transform=h_ds.transform,
            src_crs=h_ds.crs,
            dst_transform=jrc_tr,
            dst_crs=jrc_ds.crs,
            resampling=Resampling.nearest,
        )
        hansen_on_jrc = np.maximum(hansen_on_jrc, tile_buf)

    jrc_forest_mask = (jrc_arr == 1) & mask
    hansen_loss_mask = (hansen_on_jrc >= 21) & mask
    eudr_def_mask = jrc_forest_mask & hansen_loss_mask

    eff_ha = area_ha if area_ha > 0 else 0.0
    jrc_forest_ha = eff_ha * (int(jrc_forest_mask.sum()) / total_pix)
    hansen_loss_ha = eff_ha * (int(hansen_loss_mask.sum()) / total_pix)
    eudr_def_ha = eff_ha * (int(eudr_def_mask.sum()) / total_pix)
    eudr_def_pct = (int(eudr_def_mask.sum()) / total_pix) * 100.0
    hansen_years = sorted(int(y) + 2000 for y in np.unique(hansen_on_jrc[hansen_loss_mask]))
    eudr_years = sorted(int(y) + 2000 for y in np.unique(hansen_on_jrc[eudr_def_mask]))

    protected_hit = next((name for name, pgeom in protected_layers if pgeom.intersects(shp)), None)

    if int(eudr_def_mask.sum()) > 0:
        verdict = "Fail"
        status = "rejected"
        code = "eudr_deforestation_detected"
        reason = (
            f"Post-2020 deforestation on 2020 JRC forest baseline: "
            f"{eudr_def_ha:.3f} ha ({eudr_def_pct:.1f}%) in {eudr_years}."
        )
    elif int(hansen_loss_mask.sum()) > 0:
        verdict = "Review"
        status = "review"
        code = "hansen_loss_outside_jrc_forest"
        reason = (
            f"Post-2020 Hansen tree cover loss ({hansen_loss_ha:.3f} ha in {hansen_years}) "
            f"falls outside JRC 2020 forest baseline."
        )
    elif protected_hit is not None:
        verdict = "Review"
        status = "review"
        code = "protected_area_intersection"
        reason = f"Overlaps OpenStreetMap protected area ({protected_hit})."
    else:
        verdict = "Pass"
        status = "compliant"
        code = "eudr_clear"
        if jrc_forest_ha > 0:
            reason = (
                f"No EUDR deforestation: {jrc_forest_ha:.3f} ha JRC 2020 forest with "
                f"0.000 ha Hansen post-2020 loss."
            )
        else:
            reason = "No EUDR deforestation: 0.000 ha overlap with JRC 2020 forest and Hansen post-2020 loss."

    return {
        "plot_id": plot_id,
        "category": category,
        "verdict": verdict,
        "status": status,
        "reason_codes": [code],
        "reason": reason,
        "reasons": [{
            "code": code,
            "messageEn": reason,
            "inputs": {
                "plot_ha": round(eff_ha, 3),
                "jrc_forest_2020_ha": round(jrc_forest_ha, 3),
                "hansen_loss_post2020_ha": round(hansen_loss_ha, 3),
                "eudr_deforestation_ha": round(eudr_def_ha, 3),
                "eudr_deforestation_pct": round(eudr_def_pct, 2),
                "hansen_loss_years": hansen_years,
                "eudr_loss_years": eudr_years,
                "art9_polygon_required": art9_polygon_required,
                "protected_area_hit": protected_hit,
                "jrc_source": jrc_src,
                "hansen_source": h_src,
            },
        }],
        "invalid_geometry": False,
        "plot_ha": round(eff_ha, 3),
        "art9_polygon_required": art9_polygon_required,
        "jrc_forest_2020_ha": round(jrc_forest_ha, 3),
        "hansen_loss_post2020_ha": round(hansen_loss_ha, 3),
        "eudr_deforestation_ha": round(eudr_def_ha, 3),
        "eudr_deforestation_pct": round(eudr_def_pct, 2),
        "protected_area_hit": protected_hit,
        "loss_years": hansen_years,
        "ruleset_id": RULESET_ID,
        "ruleset_epoch": ruleset_epoch,
        "dataset_epoch": DATASET_EPOCH,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", nargs="?", default=None, help="optional output JSON path")
    parser.add_argument("--plots", default=os.environ.get("EUDR_PLOTS", str(DEFAULT_PLOTS)))
    parser.add_argument("--protected", default=os.environ.get("EUDR_PROTECTED", str(DEFAULT_PROTECTED)))
    parser.add_argument("--tiles-dir", default=str(DEFAULT_TILES_DIR))
    parser.add_argument("--out", default=None, help="output JSON path")
    args = parser.parse_args()

    out_path = args.out or args.output
    plots_path = Path(args.plots)
    plots_data = json.loads(plots_path.read_text(encoding="utf-8"))
    tiles_dir = Path(args.tiles_dir)
    protected_layers = load_protected_layers(Path(args.protected))

    try:
        rel_plots = str(plots_path.resolve().relative_to(ROOT.resolve()))
    except ValueError:
        rel_plots = str(plots_path)

    jrc_cache: dict = {}
    hansen_cache: dict = {}
    try:
        results = [
            evaluate_plot(feat, tiles_dir, protected_layers, jrc_cache, hansen_cache)
            for feat in plots_data["features"]
        ]
    finally:
        for ds, _ in jrc_cache.values():
            ds.close()
        for ds, _ in hansen_cache.values():
            ds.close()

    payload = {
        "verifier": "script/eudr_verifier.py",
        "plots_file": rel_plots,
        "dataset_epoch": DATASET_EPOCH,
        "ruleset_id": RULESET_ID,
        "ruleset_epoch": keccak256_hex(RULESET_ID),
        "datasets": {
            "jrc_gfc2020_v4": "doi:10.2905/JRC.3KATEH8 (10 m forest mask at 31 Dec 2020)",
            "hansen_gfc_2025_v1_13": "GFC-2025-v1.13 (30 m lossyear >= 2021)",
            "osm_protected": "script/layer_protected.geojson (OpenStreetMap, ODbL 1.0)",
            "eudr_art9": "Point allowed <= 4.0 ha, polygon required > 4.0 ha, >= 6 decimal places, valid WGS84 >= 0.01 ha",
        },
        "results": results,
    }
    text = json.dumps(payload, indent=2) + "\n"
    if out_path:
        Path(out_path).parent.mkdir(parents=True, exist_ok=True)
        Path(out_path).write_text(text, encoding="utf-8")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
