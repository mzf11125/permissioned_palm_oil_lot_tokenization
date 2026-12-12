#!/usr/bin/env python3
"""Sample 6 synthetic plot polygons inside detected oil palm pixels (Descals et al. 2024 OP-YoP v1.2).

Fixed random seed: 20261211.
"""

from __future__ import annotations

import json
import os
import random
from pathlib import Path

import numpy as np
import rasterio
from shapely.geometry import Polygon, box, shape
from shapely.ops import unary_union

SEED = 20261211
ROOT = Path(__file__).resolve().parent.parent
DESCALS_DIR = Path(
    os.environ.get("DESCALS_TILES_DIR", str(Path.home() / ".cache/tawf-lead/geo-tiles/descals"))
)
REGION_GEOJSON = Path(
    os.environ.get(
        "RIAU_REGION_GEOJSON",
        str(Path.home() / "Documents/Github/thesis-paper/prototype/data/layers/layer_supported_region_idn.geojson"),
    )
)
OUT_PATH = ROOT / "results/real-oilpalm-plots/plots.geojson"

# Target planting-year bands across 6 distinct tiles
TARGET_BANDS = [
    ("real-op-1", (1990, 2000)),
    ("real-op-2", (2001, 2008)),
    ("real-op-3", (2009, 2014)),
    ("real-op-4", (2015, 2018)),
    ("real-op-5", (2019, 2020)),
    ("real-op-6", (2021, 2022)),
]


def _load_riau_land():
    data = json.loads(REGION_GEOJSON.read_text(encoding="utf-8"))
    geoms = [shape(f["geometry"]) for f in data["features"] if f.get("geometry")]
    return unary_union(geoms)


def main() -> None:
    rng = random.Random(SEED)
    riau = _load_riau_land()
    tiles = sorted(DESCALS_DIR.glob("GlobalOilPalm_OP-YoP_*.tif"))
    if not tiles:
        raise RuntimeError(f"No Descals tiles found in {DESCALS_DIR}")

    # Shuffle tile order deterministically per band so plots spread across Riau
    used_tiles = set()
    features = []

    half_deg = 0.00072  # ~160 m x 160 m (~2.56 ha)

    for plot_id, (y_min, y_max) in TARGET_BANDS:
        cand_tiles = [t for t in tiles if t.name not in used_tiles]
        rng.shuffle(cand_tiles)
        chosen = None

        for tile_path in cand_tiles:
            with rasterio.open(tile_path) as ds:
                arr = ds.read(1)
                # Find 6x6 blocks where all pixels are detected oil palm (>0)
                # and center pixel is in [y_min, y_max]
                in_band = (arr >= y_min) & (arr <= y_max)
                if not np.any(in_band):
                    continue
                ys, xs = np.where(in_band)
                # Sample up to 300 candidate centers deterministically
                indices = list(range(len(ys)))
                rng.shuffle(indices)
                for idx in indices[:300]:
                    r, c = int(ys[idx]), int(xs[idx])
                    if r < 4 or c < 4 or r >= arr.shape[0] - 4 or c >= arr.shape[1] - 4:
                        continue
                    patch = arr[r - 3 : r + 4, c - 3 : c + 4]
                    if np.any(patch == 0):
                        continue
                    cx, cy = ds.xy(r, c)
                    minx = round(cx - half_deg, 6)
                    miny = round(cy - half_deg, 6)
                    maxx = round(cx + half_deg, 6)
                    maxy = round(cy + half_deg, 6)
                    poly = box(minx, miny, maxx, maxy)
                    if not poly.is_valid or not riau.contains(poly):
                        continue
                    # Compute dominant planting year inside the plot
                    vals = patch[patch > 0]
                    planting_year = int(np.median(vals))
                    if not (y_min <= planting_year <= y_max):
                        continue
                    chosen = {
                        "type": "Feature",
                        "properties": {
                            "id": plot_id,
                            "planting_year": planting_year,
                            "tile": tile_path.name,
                            "source": "Descals et al. 2024 OP-YoP v1.2",
                        },
                        "geometry": {
                            "type": "Polygon",
                            "coordinates": [[
                                [minx, miny],
                                [maxx, miny],
                                [maxx, maxy],
                                [minx, maxy],
                                [minx, miny],
                            ]],
                        },
                    }
                    used_tiles.add(tile_path.name)
                    break
            if chosen is not None:
                break

        if chosen is None:
            raise RuntimeError(f"Could not find plot for {plot_id} in band {y_min}-{y_max}")
        features.append(chosen)
        coords = chosen["geometry"]["coordinates"][0][0]
        print(
            f"{plot_id}: year={chosen['properties']['planting_year']} "
            f"tile={chosen['properties']['tile']} corner=({coords[0]:.3f}, {coords[1]:.3f})"
        )

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(
        json.dumps({"type": "FeatureCollection", "features": features}, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"wrote {OUT_PATH}")


if __name__ == "__main__":
    main()
