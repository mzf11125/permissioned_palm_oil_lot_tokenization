# Sampled Real Oil Palm Plots (Descals et al. 2024 OP-YoP v1.2)

These are sampled real oil palm locations with no ownership data, and these verdicts are screening results, not compliance findings.

## Sampling Command and Seed

- Script: `script/sample_real_oilpalm_plots.py`
- Random seed: `20261211`
- Output: `results/real-oilpalm-plots/plots.geojson` (6 ~2.55 ha square polygons across 6 distinct Riau tiles in Descals et al. 2024 GlobalOilPalm OP-YoP v1.2, Zenodo `10.5281/zenodo.13379129`, CC BY 4.0)

## Verifier Command

```bash
python3 script/eudr_verifier.py \
  --plots results/real-oilpalm-plots/plots.geojson \
  --out results/real-oilpalm-plots/verdicts.json
```

Output is saved in `results/real-oilpalm-plots/verdicts.json` using ruleset `EUDR-2023-1115-ART2-ART9-V3+JRC:GFC2020-V4(doi:10.2905/JRC.3KATEH8)+HANSEN:GFC-2025-v1.13(lossyear>=2021)+OSM:PROTECTED(ODbL-1.0)`.
