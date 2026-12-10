#!/usr/bin/env python3
"""In-repo EUDR geospatial verifier for palm oil plot polygons.

Evaluates Regulation (EU) 2023/1115 (EUDR) rules directly against real raster datasets:
  1. Article 9(1)(d) geolocation & geometry validity (WGS84, closed non-self-intersecting
     polygon, >= 0.01 ha, polygon required for plots > 4.0 ha).
  2. Article 2(1)/2(3)/2(4) deforestation-free cutoff check:
     - JRC GFC2020 v4 forest mask at 31 Dec 2020 (Map == 1, 10 m)
     - Hansen GFC-2025-v1.13 tree-cover loss (lossyear >= 21, i.e. 2021-2025, 30 m)
     - EUDR deforestation = pixels inside plot where JRC_2020 == 1 AND Hansen lossyear >= 21.

Usage:
  python3 script/eudr_verifier.py [output.json]
  EUDR_PLOTS=... EUDR_TILES_DIR=... python3 script/eudr_verifier.py --out output.json
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

import numpy as np
import rasterio
from Crypto.Hash import keccak
from pyproj import Geod
from rasterio.features import geometry_mask
from rasterio.warp import Resampling, reproject
from shapely.geometry import shape
from shapely.validation import explain_validity

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_PLOTS = ROOT / "script/plots.geojson"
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
    "EUDR-2023-1115-ART2-ART9-V1"
    "+JRC:GFC2020-V4(doi:10.2905/JRC.3KATEH8)"
    "+HANSEN:GFC-2025-v1.13(lossyear>=2021)"
)
DATASET_EPOCH = 1
MIN_AREA_HA = 0.01
ART9_POLYGON_THRESHOLD_HA = 4.0
MATERIAL_MIN_HA = 0.1
MATERIAL_FRACTION = 0.05

GEOD = Geod(ellps="WGS84")


def keccak256_hex(text: str) -> str:
    digest = keccak.new(digest_bits=256)
    digest.update(text.encode("utf-8"))
    return "0x" + digest.hexdigest()


def hansen_tile_name(lon: float, lat: float) -> str:
    lat_deg = 10 if lat >= 0 else 0
    lat_hemi = "N"
    lon_deg = int(lon // 10) * 10
    lon_hemi = "E" if lon_deg >= 0 else "W"
    return f"{lat_deg:02d}{lat_hemi}_{abs(lon_deg):03d}{lon_hemi}"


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


def check_article9_geometry(geometry: dict) -> tuple[bool, list[dict], float | None]:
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

    if not shp.is_valid:
        detail = explain_validity(shp)
        code = "self_intersection" if "Self-intersection" in detail or "Ring Self-intersection" in detail else "invalid_geometry"
        return False, [{
            "code": code,
            "messageEn": f"Article 9 geometry invalid ({detail}).",
            "inputs": {"detail": detail},
        }], None

    if geom_type == "Point":
        return False, [{
            "code": "point_geometry_unscreened",
            "messageEn": "Point geometry cannot be screened by polygon overlay.",
        }], 0.0

    area_ha = abs(GEOD.geometry_area_perimeter(shp)[0]) / 10000.0
    if area_ha < MIN_AREA_HA:
        return False, [{
            "code": "area_too_small",
            "messageEn": f"Plot area {area_ha:.4f} ha is below {MIN_AREA_HA} ha minimum.",
        }], area_ha

    return True, [], area_ha


def evaluate_plot(feature: dict, tiles_dir: Path, jrc_cache: dict, hansen_cache: dict) -> dict:
    plot_id = feature.get("id") or feature.get("properties", {}).get("id")
    category = feature.get("properties", {}).get("category")
    geometry = feature.get("geometry")
    ruleset_epoch = keccak256_hex(RULESET_ID)

    valid, geo_reasons, area_ha = check_article9_geometry(geometry)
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
            "loss_years": [],
            "ruleset_id": RULESET_ID,
            "ruleset_epoch": ruleset_epoch,
            "dataset_epoch": DATASET_EPOCH,
        }

    shp = shape(geometry)
    minx, miny, maxx, maxy = shp.bounds
    art9_polygon_required = area_ha > ART9_POLYGON_THRESHOLD_HA

    jrc_key = "N10" if miny >= 0 else "N0"
    if jrc_key not in jrc_cache:
        jrc_cache[jrc_key] = open_jrc_dataset(tiles_dir, miny)
    jrc_ds, jrc_src = jrc_cache[jrc_key]

    h_tile = hansen_tile_name(minx, miny)
    if h_tile not in hansen_cache:
        hansen_cache[h_tile] = open_hansen_dataset(tiles_dir, minx, miny)
    h_ds, h_src = hansen_cache[h_tile]

    jrc_win = rasterio.windows.from_bounds(minx, miny, maxx, maxy, jrc_ds.transform).round_offsets().round_lengths()
    jrc_arr = jrc_ds.read(1, window=jrc_win)
    jrc_tr = jrc_ds.window_transform(jrc_win)

    mask = geometry_mask([geometry], out_shape=jrc_arr.shape, transform=jrc_tr, invert=True, all_touched=False)
    total_pix = int(mask.sum())
    if total_pix == 0:
        raise RuntimeError(f"Plot {plot_id} covered 0 pixels at 10 m JRC grid")

    hansen_on_jrc = np.zeros(jrc_arr.shape, dtype=np.uint8)
    reproject(
        source=rasterio.band(h_ds, 1),
        destination=hansen_on_jrc,
        src_transform=h_ds.transform,
        src_crs=h_ds.crs,
        dst_transform=jrc_tr,
        dst_crs=jrc_ds.crs,
        resampling=Resampling.nearest,
    )

    jrc_forest_mask = (jrc_arr == 1) & mask
    hansen_loss_mask = (hansen_on_jrc >= 21) & mask
    eudr_def_mask = jrc_forest_mask & hansen_loss_mask

    jrc_forest_ha = area_ha * (int(jrc_forest_mask.sum()) / total_pix)
    hansen_loss_ha = area_ha * (int(hansen_loss_mask.sum()) / total_pix)
    eudr_def_ha = area_ha * (int(eudr_def_mask.sum()) / total_pix)
    eudr_def_pct = (eudr_def_ha / area_ha) * 100.0 if area_ha > 0 else 0.0
    hansen_years = sorted(int(y) + 2000 for y in np.unique(hansen_on_jrc[hansen_loss_mask]))
    eudr_years = sorted(int(y) + 2000 for y in np.unique(hansen_on_jrc[eudr_def_mask]))

    material_limit = max(MATERIAL_MIN_HA, area_ha * MATERIAL_FRACTION)
    if eudr_def_ha >= material_limit:
        verdict = "Fail"
        status = "rejected"
        code = "eudr_deforestation_detected"
        reason = (
            f"Post-2020 deforestation on 2020 JRC forest baseline: "
            f"{eudr_def_ha:.3f} ha ({eudr_def_pct:.1f}%) in {eudr_years}."
        )
    elif eudr_def_ha > 0.0:
        verdict = "Review"
        status = "review"
        code = "eudr_minor_deforestation_overlap"
        reason = (
            f"Minor post-2020 deforestation overlap on 2020 JRC forest baseline: "
            f"{eudr_def_ha:.3f} ha ({eudr_def_pct:.2f}%)."
        )
    else:
        verdict = "Pass"
        status = "compliant"
        code = "eudr_clear"
        if hansen_loss_ha > 0 and jrc_forest_ha == 0:
            reason = (
                f"No EUDR deforestation: 0.000 ha JRC 2020 forest; Hansen loss "
                f"({hansen_loss_ha:.3f} ha in {hansen_years}) is outside 2020 forest baseline."
            )
        elif jrc_forest_ha > 0 and hansen_loss_ha == 0:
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
                "plot_ha": round(area_ha, 3),
                "jrc_forest_2020_ha": round(jrc_forest_ha, 3),
                "hansen_loss_post2020_ha": round(hansen_loss_ha, 3),
                "eudr_deforestation_ha": round(eudr_def_ha, 3),
                "eudr_deforestation_pct": round(eudr_def_pct, 2),
                "hansen_loss_years": hansen_years,
                "eudr_loss_years": eudr_years,
                "art9_polygon_required": art9_polygon_required,
                "jrc_source": jrc_src,
                "hansen_source": h_src,
            },
        }],
        "invalid_geometry": False,
        "plot_ha": round(area_ha, 3),
        "art9_polygon_required": art9_polygon_required,
        "jrc_forest_2020_ha": round(jrc_forest_ha, 3),
        "hansen_loss_post2020_ha": round(hansen_loss_ha, 3),
        "eudr_deforestation_ha": round(eudr_def_ha, 3),
        "eudr_deforestation_pct": round(eudr_def_pct, 2),
        "loss_years": hansen_years,
        "ruleset_id": RULESET_ID,
        "ruleset_epoch": ruleset_epoch,
        "dataset_epoch": DATASET_EPOCH,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", nargs="?", default=None, help="optional output JSON path")
    parser.add_argument("--plots", default=os.environ.get("EUDR_PLOTS", str(DEFAULT_PLOTS)))
    parser.add_argument("--tiles-dir", default=str(DEFAULT_TILES_DIR))
    parser.add_argument("--out", default=None, help="output JSON path")
    args = parser.parse_args()

    out_path = args.out or args.output
    plots_data = json.loads(Path(args.plots).read_text(encoding="utf-8"))
    tiles_dir = Path(args.tiles_dir)

    jrc_cache: dict = {}
    hansen_cache: dict = {}
    try:
        results = [
            evaluate_plot(feat, tiles_dir, jrc_cache, hansen_cache)
            for feat in plots_data["features"]
        ]
    finally:
        for ds, _ in jrc_cache.values():
            ds.close()
        for ds, _ in hansen_cache.values():
            ds.close()

    payload = {
        "verifier": "script/eudr_verifier.py",
        "plots_file": str(args.plots),
        "dataset_epoch": DATASET_EPOCH,
        "ruleset_id": RULESET_ID,
        "ruleset_epoch": keccak256_hex(RULESET_ID),
        "datasets": {
            "jrc_gfc2020_v4": "doi:10.2905/JRC.3KATEH8 (10 m forest mask at 31 Dec 2020)",
            "hansen_gfc_2025_v1_13": "GFC-2025-v1.13 (30 m lossyear >= 2021)",
            "eudr_art9": "Polygon required for plots > 4.0 ha, valid WGS84 closed ring >= 0.01 ha",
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
