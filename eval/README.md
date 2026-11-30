# eval/ (EVAL-A)
Run from repo root, with forge on PATH.
- Tests: `FOUNDRY_CONFIG=eval/foundry.toml forge test` (add `-vv` to see reentrancy logs)
- Isolated gas: `python3 eval/gas_isolated.py`
- Onboarding gas: `FOUNDRY_CONFIG=eval/foundry.toml forge test --isolate --match-test test_onboard -vvvv`
- Slither: install in a venv (`pip install slither-analyzer`), then `slither src/standards/<dir>/<File>.sol --filter-paths lib/ --solc-remaps "@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/"`
Reports: REPORT.md, fairness-audit.md, threat-model.md, feasibility.md
