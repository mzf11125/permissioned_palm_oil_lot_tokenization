#!/usr/bin/env node
// Run the companion Paper B verifier on the six real corpus plots with its committed real data layers.
// Read only: this script never writes into the thesis-paper repository. It prints one JSON object to
// stdout (verdicts, reason codes and messages, ruleset id, layer counts). Secrets are not used here.
//
// Usage: node script/geospatial_verdicts.mjs [output.json]
//   THESIS_PROTOTYPE  path to thesis-paper/prototype (default: ../thesis-paper/prototype from this repo)
//   THESIS_CORPUS     corpus path (default: <prototype>/data/corpus/corpus.geojson)
//   THESIS_LAYERS     layer dir (default: <prototype>/data/layers)
//
// The verdict for a plot is the worst status of the real GIS predicate: compliant -> Pass,
// review -> Review, rejected -> Fail. The ruleset id is the one the companion oracle signs under
// with those exact layer bytes, so its keccak is the rulesetEpoch field of the token claim.
import { readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = fileURLToPath(new URL('.', import.meta.url));
const prototype = resolve(process.env.THESIS_PROTOTYPE ?? `${here}../../thesis-paper/prototype`);
const corpusPath = process.env.THESIS_CORPUS ?? `${prototype}/data/corpus/corpus.geojson`;
const layerDir = process.env.THESIS_LAYERS ?? `${prototype}/data/layers`;

const { createOracle, loadLayers, oracleRulesetId } = await import(`${prototype}/packages/oracle/src/index.js`);
const { REASON_CATALOGUE } = await import(`${prototype}/packages/core/src/reasons.js`);

const PLOT_IDS = [
  'compliant-000',
  'non_compliant-012',
  'boundary_overlap-024',
  'adjacent_to_loss-040',
  'invalid_geometry-052',
  'protected_or_baseline-061',
];
const STATUS_TO_VERDICT = { compliant: 'Pass', review: 'Review', rejected: 'Fail' };

const corpus = JSON.parse(readFileSync(corpusPath, 'utf8'));
const byId = Object.fromEntries(corpus.features.map((f) => [f.id, f]));
const layers = loadLayers(layerDir.endsWith('/') ? layerDir : `${layerDir}/`);
const rulesetId = oracleRulesetId({ layers });
const datasetEpoch = 1;
// The chain and wallet are only used to construct the oracle; neither is used by evaluate().
const oracle = createOracle({
  chain: { chainId: 31337, attestorAddress: '0x0000000000000000000000000000000000000001', signTypedData: async () => '0x' },
  layers,
  datasetEpoch,
  wallet: '0x0000000000000000000000000000000000000002',
  ttlSeconds: 3600,
});

const results = [];
for (const plotId of PLOT_IDS) {
  const feature = byId[plotId];
  if (!feature) throw new Error(`plot not found in corpus: ${plotId}`);
  const evaluated = oracle.evaluate({
    plots: [{ plot_id: plotId, geometry: feature.geometry }],
    deliveries: [],
    intent: {},
  });
  const r = evaluated.results[0];
  const reasons = (r.rules ?? []).map((rule) => ({
    code: rule.rule,
    label: rule.label ?? null,
    status: rule.status ?? null,
    messageEn: REASON_CATALOGUE[rule.rule]?.en(rule.inputs ?? {}) ?? rule.label ?? rule.rule,
    inputs: rule.inputs ?? {},
  }));
  const invalidGeometry = reasons.some((x) => ['self_intersection', 'invalid_geometry', 'invalid_polygon',
    'coordinate_out_of_range', 'swapped_lat_lng', 'too_few_vertices'].includes(x.code));
  results.push({
    plot_id: plotId,
    category: feature.properties.category ?? null,
    expected_verdict: feature.properties.expected_verdict ?? null,
    verdict: STATUS_TO_VERDICT[r.status],
    status: r.status,
    reason_codes: reasons.map((x) => x.code),
    // The first failing check is the reason recorded in the report and the CSV.
    reason: reasons[0]?.messageEn ?? 'no failing check',
    reasons,
    invalid_geometry: invalidGeometry,
    ruleset_id: rulesetId,
    ruleset_epoch: null, // filled by the Python claim builder with keccak256(rulesetId)
    dataset_epoch: datasetEpoch,
  });
}

const out = {
  verifier: 'thesis-paper/prototype createOracle.evaluate',
  prototype,
  corpus: corpusPath,
  layers: layerDir,
  dataset_epoch: datasetEpoch,
  ruleset_id: rulesetId,
  layer_counts: layers.counts,
  forest_baseline: layers.forestBaseline,
  loss_layer: layers.lossLayer,
  legality: layers.legality,
  results,
};
const json = JSON.stringify(out, null, 2) + '\n';
const outputFile = process.argv[2];
if (outputFile) writeFileSync(outputFile, json);
else process.stdout.write(json);
