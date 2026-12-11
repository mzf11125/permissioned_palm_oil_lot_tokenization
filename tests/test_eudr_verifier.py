#!/usr/bin/env python3
"""Unit tests for script/eudr_verifier.py covering every EUDR rule."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
import rasterio
from rasterio.transform import from_origin

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "script"))
import eudr_verifier as ev  # noqa: E402


def _write_raster(path: Path, data: np.ndarray, west: float, north: float, res: float) -> None:
    transform = from_origin(west, north, res, res)
    with rasterio.open(
        path,
        "w",
        driver="GTiff",
        height=data.shape[0],
        width=data.shape[1],
        count=1,
        dtype=np.uint8,
        crs="EPSG:4326",
        transform=transform,
    ) as dst:
        dst.write(data, 1)


def _rect_poly(w: float, s: float, e: float, n: float) -> dict:
    return {
        "type": "Polygon",
        "coordinates": [[[w, s], [e, s], [e, n], [w, n], [w, s]]],
    }


class TestEudrVerifier(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.tdir = Path(self.tmp.name)
        # 100x100 pixels at 0.0001 deg (~11 m), covering lon [101.000, 101.010], lat [0.990, 1.000]
        self.jrc_data = np.zeros((100, 100), dtype=np.uint8)
        self.han_data = np.zeros((40, 40), dtype=np.uint8)

        # JRC forest = 1 in left half (cols 0..49 -> lon 101.000..101.005)
        self.jrc_data[:, :50] = 1
        # Hansen lossyear = 22 (2022) in top half (rows 0..19 -> lat 0.995..1.000)
        self.han_data[:20, :] = 22
        # Hansen lossyear = 20 (2020 pre-cutoff) in bottom-left quadrant (rows 20..39, cols 0..19)
        self.han_data[20:, :20] = 20

        _write_raster(self.tdir / "JRC_GFC2020_V4_N10_E100.tif", self.jrc_data, 101.000, 1.000, 0.0001)
        _write_raster(self.tdir / "Hansen_GFC-2025-v1.13_lossyear_10N_100E.tif", self.han_data, 101.000, 1.000, 0.00025)

        prot_path = self.tdir / "protected.geojson"
        prot_path.write_text(json.dumps({
            "type": "FeatureCollection",
            "features": [{
                "type": "Feature",
                "properties": {"name": "Test Protected Reserve"},
                "geometry": _rect_poly(101.008001, 0.990001, 101.009999, 0.992001),
            }],
        }), encoding="utf-8")
        self.protected = ev.load_protected_layers(prot_path)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def _eval(self, feat: dict) -> dict:
        jrc_cache, han_cache = {}, {}
        try:
            return ev.evaluate_plot(feat, self.tdir, self.protected, jrc_cache, han_cache)
        finally:
            for ds, _ in jrc_cache.values():
                ds.close()
            for ds, _ in han_cache.values():
                ds.close()

    def test_loss_inside_jrc_forest_fails(self) -> None:
        # Top-left: JRC=1 AND Hansen=22 -> material deforestation -> Fail
        res = self._eval({
            "id": "defor-fail",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.000501, 0.996001, 101.002001, 0.997501),
        })
        self.assertEqual(res["verdict"], "Fail")
        self.assertFalse(res["invalid_geometry"])
        self.assertEqual(res["reason_codes"], ["eudr_deforestation_detected"])
        self.assertGreater(res["eudr_deforestation_ha"], 0.1)

    def test_any_loss_inside_jrc_forest_fails(self) -> None:
        # Narrow polygon spanning JRC=1/Hansen=20 with a 1-pixel sliver into Hansen=22 (~0.02 ha) -> Fail (no de minimis)
        res = self._eval({
            "id": "sliver-fail",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.000501, 0.990501, 101.000801, 0.995121),
        })
        self.assertEqual(res["verdict"], "Fail")
        self.assertEqual(res["reason_codes"], ["eudr_deforestation_detected"])

    def test_loss_outside_jrc_forest_reviews(self) -> None:
        # Top-right: JRC=0, Hansen=22 -> post-2020 Hansen loss outside 2020 forest baseline -> Review
        res = self._eval({
            "id": "nonfor-review",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.005501, 0.996001, 101.007001, 0.997501),
        })
        self.assertEqual(res["verdict"], "Review")
        self.assertEqual(res["reason_codes"], ["hansen_loss_outside_jrc_forest"])
        self.assertEqual(res["eudr_deforestation_ha"], 0.0)
        self.assertGreater(res["hansen_loss_post2020_ha"], 0.0)

    def test_pre_cutoff_2020_loss_inside_jrc_forest_passes(self) -> None:
        # Bottom-left: JRC=1, Hansen=20 (pre-2021) -> Pass
        res = self._eval({
            "id": "pre2021-pass",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.000501, 0.991001, 101.002001, 0.992501),
        })
        self.assertEqual(res["verdict"], "Pass")
        self.assertEqual(res["eudr_deforestation_ha"], 0.0)

    def test_osm_protected_overlap_reviews(self) -> None:
        # Bottom-right overlapping Test Protected Reserve -> Review
        res = self._eval({
            "id": "osm-rev",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.008101, 0.990501, 101.009101, 0.991501),
        })
        self.assertEqual(res["verdict"], "Review")
        self.assertEqual(res["reason_codes"], ["protected_area_intersection"])
        self.assertEqual(res["protected_area_hit"], "Test Protected Reserve")

    def test_art9_large_polygon_passes(self) -> None:
        # > 4 ha polygon in clear bottom-right (avoiding protected area)
        res = self._eval({
            "id": "large-poly",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.005101, 0.992201, 101.007501, 0.994501),
        })
        self.assertGreater(res["plot_ha"], 4.0)
        self.assertTrue(res["art9_polygon_required"])
        self.assertEqual(res["verdict"], "Pass")

    def test_art9_point_under_4ha_allowed(self) -> None:
        res = self._eval({
            "id": "pt-small",
            "properties": {"category": "test", "area_ha": 3.5},
            "geometry": {"type": "Point", "coordinates": [101.006001, 0.993001]},
        })
        self.assertEqual(res["verdict"], "Pass")
        self.assertFalse(res["invalid_geometry"])

    def test_art9_point_over_4ha_fails_unsigned(self) -> None:
        res = self._eval({
            "id": "pt-large",
            "properties": {"category": "test", "area_ha": 4.5},
            "geometry": {"type": "Point", "coordinates": [101.006001, 0.993001]},
        })
        self.assertEqual(res["verdict"], "Fail")
        self.assertTrue(res["invalid_geometry"])
        self.assertEqual(res["reason_codes"], ["art9_polygon_required"])

    def test_art9_insufficient_decimals_fails_unsigned(self) -> None:
        res = self._eval({
            "id": "low-prec",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.005, 0.992, 101.007, 0.994),
        })
        self.assertEqual(res["verdict"], "Fail")
        self.assertTrue(res["invalid_geometry"])
        self.assertEqual(res["reason_codes"], ["insufficient_coordinate_precision"])

    def test_art9_self_intersection_fails_unsigned(self) -> None:
        res = self._eval({
            "id": "bowtie",
            "properties": {"category": "test"},
            "geometry": {
                "type": "Polygon",
                "coordinates": [[[101.005001, 0.992001], [101.007001, 0.994001], [101.005001, 0.994001], [101.007001, 0.992001], [101.005001, 0.992001]]],
            },
        })
        self.assertEqual(res["verdict"], "Fail")
        self.assertTrue(res["invalid_geometry"])
        self.assertEqual(res["reason_codes"], ["self_intersection"])

    def test_art9_area_too_small_fails_unsigned(self) -> None:
        res = self._eval({
            "id": "tiny",
            "properties": {"category": "test"},
            "geometry": _rect_poly(101.006001, 0.993001, 101.006021, 0.993021),
        })
        self.assertEqual(res["verdict"], "Fail")
        self.assertTrue(res["invalid_geometry"])
        self.assertEqual(res["reason_codes"], ["area_too_small"])

    def test_art9_trailing_zero_precision(self) -> None:
        # One 6-decimal coordinate with remaining 5-decimal coordinates (JSON drops trailing 0) -> accepted
        self.assertTrue(ev.check_six_decimals({
            "type": "Polygon",
            "coordinates": [[[101.00512, 0.99212], [101.00712, 0.99212], [101.00712, 0.994121], [101.00512, 0.99412], [101.00512, 0.99212]]],
        }))
        # All 5-decimal coordinates -> rejected
        self.assertFalse(ev.check_six_decimals({
            "type": "Polygon",
            "coordinates": [[[101.00512, 0.99212], [101.00712, 0.99212], [101.00712, 0.99412], [101.00512, 0.99412], [101.00512, 0.99212]]],
        }))

    def test_hansen_tile_edge_mosaic(self) -> None:
        # Straddle lon=100.0 (10N_090E west, 10N_100E east) with loss only in the east tile
        with tempfile.TemporaryDirectory() as edge_dir:
            edir = Path(edge_dir)
            jrc = np.ones((100, 100), dtype=np.uint8)
            _write_raster(edir / "JRC_GFC2020_V4_N10_E100.tif", jrc, 99.995, 1.000, 0.0001)
            han_w = np.zeros((20, 20), dtype=np.uint8)
            han_e = np.full((20, 20), 23, dtype=np.uint8)
            _write_raster(edir / "Hansen_GFC-2025-v1.13_lossyear_10N_090E.tif", han_w, 99.995, 1.000, 0.00025)
            _write_raster(edir / "Hansen_GFC-2025-v1.13_lossyear_10N_100E.tif", han_e, 100.000, 1.000, 0.00025)
            jrc_cache, han_cache = {}, {}
            try:
                res = ev.evaluate_plot(
                    {
                        "id": "tile-edge",
                        "properties": {"category": "test"},
                        "geometry": _rect_poly(99.998001, 0.996001, 100.002001, 0.998001),
                    },
                    edir,
                    [],
                    jrc_cache,
                    han_cache,
                )
            finally:
                for ds, _ in jrc_cache.values():
                    ds.close()
                for ds, _ in han_cache.values():
                    ds.close()
            self.assertEqual(res["verdict"], "Fail")
            self.assertEqual(res["reason_codes"], ["eudr_deforestation_detected"])
            self.assertIn("10N_090E", han_cache)
            self.assertIn("10N_100E", han_cache)


if __name__ == "__main__":
    unittest.main()
