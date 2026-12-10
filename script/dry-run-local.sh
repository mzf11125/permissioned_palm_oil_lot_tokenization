#!/usr/bin/env bash
# Full local dry run on anvil. Deploys the system, writes a deployment JSON and
# runs the lifecycle scenarios with ten repetitions per function. No testnet
# keys, no testnet RPC and no real funds are used.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
RPC="http://127.0.0.1:8545"
LOG="${TMPDIR:-/tmp/opencode}/palmnet-anvil.log"
mkdir -p "$(dirname "$LOG")"

anvil --silent > "$LOG" 2>&1 &
ANVIL_PID=$!
cleanup() {
  kill "$ANVIL_PID" 2>/dev/null || true
  wait "$ANVIL_PID" 2>/dev/null || true
}
trap cleanup EXIT

for _ in $(seq 1 100); do
  if cast block-number --rpc-url "$RPC" > /dev/null 2>&1; then
    break
  fi
  sleep 0.2
done
cast block-number --rpc-url "$RPC" > /dev/null

mkdir -p deployments/local results/local/anvil

forge build -D warnings
forge test

# Public deterministic development keys of anvil. Never use these anywhere else.
export DEPLOYER_PRIVATE_KEY=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80
export DEPLOYER_COMPLIANCE_KEY=0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d
export TESTNET_AGENT=0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC
export TESTNET_ISSUER=0x90F79bf6EB2c4f870365E785982E1f101E93b906
export TESTNET_INVESTOR_A=0x15d34AAf54267DB7D7c367839AAf71A00a2C6A65
export TESTNET_INVESTOR_B=0x9965507D1a55bcC2695C58ba16FB37d819B0A4dc
export DEPLOYMENT_NETWORK=anvil
export DEPLOYMENT_OUTPUT=deployments/local/anvil.json
export COMPILER_VERSION=0.8.24
export GIT_COMMIT="$(git rev-parse HEAD)"

forge script script/Deploy.s.sol:Deploy --rpc-url "$RPC" --broadcast -vvv
python3 script/finalize_deployment.py \
  broadcast/Deploy.s.sol/31337/run-latest.json \
  deployments/local/anvil.json
python3 script/run_testnet_scenarios.py --network anvil

echo "[dry-run-local] deployment: deployments/local/anvil.json"
echo "[dry-run-local] results: results/local/anvil/"
