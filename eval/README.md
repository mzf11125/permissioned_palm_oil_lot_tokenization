# eval/ (EVAL-A)
Run from repo root, with forge on PATH.
- Tests: `FOUNDRY_CONFIG=eval/foundry.toml forge test` (add `-vv` to see reentrancy logs)
- Isolated gas: `python3 eval/gas_isolated.py`
- Onboarding gas: `FOUNDRY_CONFIG=eval/foundry.toml forge test --isolate --match-test test_onboard -vvvv`
- Reproducible isolated onboarding table: install prerequisites with `forge install foundry-rs/forge-std@v1.16.2 OpenZeppelin/openzeppelin-contracts@v5.1.0`, then run `python3 eval/onboarding_gas.py` from the repo root. The runner checks `lib/forge-std` and `lib/openzeppelin-contracts`, runs `forge test --isolate --match-path eval/test/Onboarding.t.sol -vvvv`, and writes `results/eval/onboarding-gas.txt`.
- Slither: install in a venv (`pip install slither-analyzer`), then `slither src/standards/<dir>/<File>.sol --filter-paths lib/ --solc-remaps "@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/"`
Reports: REPORT.md, fairness-audit.md, threat-model.md, feasibility.md
