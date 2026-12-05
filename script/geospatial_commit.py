#!/usr/bin/env python3
"""Compute plot commitments from real polygons in the prior geospatial corpus.

Only reads the thesis corpus. Canonicalization: drop a repeated closing vertex,
scale each longitude and latitude by 1e6 with half up rounding, pack each scaled
value as a 32 byte big endian uint256, and hash the concatenation with keccak256.
This matches GeospatialClaimToken.computePlotCommitment on chain.
"""

import json
import os
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

from Crypto.Hash import keccak

CORPUS = Path(
    os.environ.get(
        "THESIS_CORPUS",
        "/home/zidan/Documents/Github/thesis-paper/prototype/data/corpus/corpus.geojson",
    )
)
OUTPUT = Path(
    os.environ.get(
        "GEOSPATIAL_OUTPUT",
        "results/eval/geospatial-plots.json",
    )
)
SCALE = 1_000_000
PLOT_IDS = [
    "compliant-000",
    "non_compliant-012",
    "boundary_overlap-024",
    "adjacent_to_loss-040",
    "invalid_geometry-052",
    "protected_or_baseline-061",
]


def scale(value):
    return int((Decimal(str(value)) * SCALE).to_integral_value(rounding=ROUND_HALF_UP))


def commitment(coordinates):
    ring = coordinates[0]
    vertices = ring[:-1] if len(ring) > 1 and ring[0] == ring[-1] else ring
    scaled = []
    for longitude, latitude in vertices:
        scaled.extend([scale(longitude), scale(latitude)])
    packed = b"".join(value.to_bytes(32, "big", signed=True) for value in scaled)
    digest = keccak.new(digest_bits=256)
    digest.update(packed)
    return scaled, "0x" + digest.hexdigest()


def main():
    corpus = json.loads(CORPUS.read_text(encoding="utf-8"))
    by_id = {feature["id"]: feature for feature in corpus["features"]}
    rows = []
    for plot_id in PLOT_IDS:
        feature = by_id[plot_id]
        scaled, plot_commitment = commitment(feature["geometry"]["coordinates"])
        rows.append(
            {
                "plot_id": plot_id,
                "category": feature["properties"].get("category"),
                "vertices": len(feature["geometry"]["coordinates"][0])
                - (1 if feature["geometry"]["coordinates"][0][0] == feature["geometry"]["coordinates"][0][-1] else 0),
                "scaled_coordinates": scaled,
                "plot_commitment": plot_commitment,
            }
        )
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps({"scale": SCALE, "plots": rows}, indent=2) + "\n", encoding="utf-8")
    for row in rows:
        print(row["plot_id"], row["category"], row["plot_commitment"])
    print("wrote", OUTPUT)


if __name__ == "__main__":
    main()
