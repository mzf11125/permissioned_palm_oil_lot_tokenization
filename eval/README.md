# eval/ (EVAL-A)
Run from repo root, with forge on PATH.
- Tests: `FOUNDRY_CONFIG=eval/foundry.toml forge test` (add `-vv` to see reentrancy logs)
- Isolated gas: `python3 eval/gas_isolated.py`
- Onboarding gas: `FOUNDRY_CONFIG=eval/foundry.toml forge test --isolate --match-test test_onboard -vvvv`
- Reproducible isolated onboarding table: install prerequisites with `forge install foundry-rs/forge-std@v1.16.2 OpenZeppelin/openzeppelin-contracts@v5.1.0`, then run `python3 eval/onboarding_gas.py` from the repo root. The runner checks `lib/forge-std` and `lib/openzeppelin-contracts`, runs `forge test --isolate --match-path eval/test/Onboarding.t.sol -vvvv`, and writes `results/eval/onboarding-gas.txt`.
- Slither: install in a venv (`pip install slither-analyzer`), then `slither src/standards/<dir>/<File>.sol --filter-paths lib/ --solc-remaps "@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/"`

## Halmos

From the repo root, rebuild the AST first. A warm forge cache needs `--force`, otherwise the existing artifacts have no `ast` key and Halmos skips every artifact.

```bash
FOUNDRY_CONFIG=eval/foundry.toml forge build --ast --force
```

Then run Halmos for each contract. Halmos1155Wide, Halmos1400, Halmos3643 and Halmos7518 need `--loop 4`. HalmosMassTest and HalmosFrozenTest need no `--loop`. The `--forge-build-out` flag points at the eval artifacts.

```bash
FOUNDRY_CONFIG=eval/foundry.toml halmos --root . --forge-build-out results/eval/out --contract <name> [--loop 4] --solver-timeout-assertion 0
```

Contract names: `HalmosMassTest`, `HalmosFrozenTest`, `Halmos1155Wide`, `Halmos1400`, `Halmos3643`, `Halmos7518`.

The four backend suites give 47 checks, and the two base contracts add 4 more, for 51 checks in total. All pass unmutated. The mutation checks are recorded in `results/eval/halmos.txt` and were not rerun here.

Reports: REPORT.md, fairness-audit.md, threat-model.md, feasibility.md
