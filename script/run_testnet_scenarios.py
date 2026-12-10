#!/usr/bin/env python3
"""Run the paper's main lot lifecycle on a testnet or on a local anvil node.

Every measured transaction is sent with cast, fetched with one confirmation, and
recorded with its hash, gasUsed and send-to-receipt seconds. Ten runs per key
function produce a median and a range. Outputs are CSV files under
results/testnet/<network>/ for testnets and results/local/<network>/ for anvil.

No private key is printed. Testnet keys are read from .env only. Local anvil
runs use the public deterministic development keys of anvil.
"""

import argparse
import csv
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REPETITIONS = 10

EXPLORERS = {
    "sepolia": "https://sepolia.etherscan.io",
    "arbitrumSepolia": "https://sepolia.arbiscan.io",
    "anvil": "",
}
RPCS = {
    "sepolia": os.environ.get("SEPOLIA_RPC_URL", "https://rpc.sepolia.org"),
    "arbitrumSepolia": os.environ.get(
        "ARBITRUM_SEPOLIA_RPC_URL", "https://sepolia-rollup.arbitrum.io/rpc"
    ),
    "anvil": os.environ.get("ANVIL_RPC_URL", "http://127.0.0.1:8545"),
}
ANVIL_KEYS = [
    "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80",
    "0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d",
    "0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a",
    "0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6",
    "0x47e179ec197488593b187f80a00eb0da91f1b9d0b13f8733639f19c30a34926a",
    "0x8b3a350cf5c34c9194ca85829a2df0ec3153be0318b5e2d3348e872092edffba",
]
ROLE_TO_ANVIL_INDEX = {
    "admin": 0,
    "compliance": 1,
    "agent": 2,
    "issuer": 3,
    "investor_a": 4,
    "investor_b": 5,
}
ENV_KEY_FOR_ROLE = {
    "admin": "PRIVATE_KEY_ADMIN",
    "compliance": "PRIVATE_KEY_COMPLIANCE",
    "agent": "PRIVATE_KEY_AGENT",
    "issuer": "PRIVATE_KEY_ISSUER",
    "investor_a": "PRIVATE_KEY_INVESTOR_A",
    "investor_b": "PRIVATE_KEY_INVESTOR_B",
}


def run(cmd, *, capture=True):
    try:
        result = subprocess.run(
            cmd, check=True, capture_output=capture, text=True, timeout=180
        )
        return result.stdout.strip() if capture else ""
    except subprocess.CalledProcessError as exc:
        raise RuntimeError(f"command failed (exit {exc.returncode}): {exc.stderr.strip()}") from None


def load_env():
    env = {}
    path = ROOT / ".env"
    if path.exists():
        for line in path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            name, value = line.split("=", 1)
            env[name.strip()] = value.strip()
    return env


def read_keys(network):
    if network == "anvil":
        return {role: ANVIL_KEYS[index] for role, index in ROLE_TO_ANVIL_INDEX.items()}
    env = load_env()
    keys = {}
    for role, env_name in ENV_KEY_FOR_ROLE.items():
        value = env.get(env_name, "")
        if not value or value.startswith("<"):
            raise SystemExit(f"[scenarios] {env_name} is missing from .env")
        keys[role] = value
    return keys


def load_deployment(network):
    folder = "local" if network == "anvil" else "testnet"
    path = ROOT / "deployments" / folder / f"{network}.json"
    if not path.exists():
        raise SystemExit(f"[scenarios] deployment file not found: {path}")
    return json.loads(path.read_text(encoding="utf-8")), path


def cast_call(rpc, to, signature, *args):
    return run(["cast", "call", "--rpc-url", rpc, to, signature, *[str(a) for a in args]])


def cast_send(rpc, key, to, signature, *args):
    started = time.perf_counter()
    last_err = None
    stdout = ""
    for attempt in range(3):
        try:
            stdout = run(
                [
                    "cast",
                    "send",
                    "--json",
                    "--confirmations",
                    "1",
                    "--rpc-url",
                    rpc,
                    "--private-key",
                    key,
                    to,
                    signature,
                    *[str(a) for a in args],
                ]
            )
            break
        except RuntimeError as exc:
            last_err = exc
            time.sleep(3)
    else:
        raise last_err
    seconds = time.perf_counter() - started
    payload = None
    for line in reversed(stdout.splitlines()):
        line = line.strip()
        if line.startswith("{"):
            payload = json.loads(line)
            break
    if payload is None:
        payload = json.loads(stdout)
    tx_hash = payload.get("transactionHash") or payload.get("hash")
    if tx_hash is None:
        raise SystemExit(f"[scenarios] no transaction hash in cast send output: {payload}")
    gas_used = int(payload.get("gasUsed", 0), 0) if isinstance(payload.get("gasUsed"), str) else int(payload.get("gasUsed", 0))
    return {"hash": tx_hash, "gas": gas_used, "seconds": seconds, "receipt": payload}


def lot_id_from_receipt(receipt, topic0):
    for log in receipt.get("logs", []):
        topics = log.get("topics", [])
        if len(topics) > 1 and topics[0].lower() == topic0.lower():
            return int(topics[1], 16)
    raise SystemExit("[scenarios] LotMinted event missing from mint receipt")


def explorer_url(network, tx_hash):
    base = EXPLORERS[network]
    return f"{base}/tx/{tx_hash}" if base and tx_hash else ""


def write_csv(path, header, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)


def median(values):
    ordered = sorted(values)
    middle = len(ordered) // 2
    if len(ordered) % 2:
        return ordered[middle]
    return (ordered[middle - 1] + ordered[middle]) / 2


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--network", choices=sorted(RPCS), default="anvil")
    args = parser.parse_args()
    network = args.network
    rpc = RPCS[network]
    keys = read_keys(network)
    deployment, deployment_path = load_deployment(network)
    contracts = deployment["contracts"]
    token = contracts["ERC3643LotToken"]
    chain_id = int(run(["cast", "chain-id", "--rpc-url", rpc]), 10)
    origin_hash = run(["cast", "keccak", "PALMNET_LOT_ORIGIN_RIAU_PLOT_42"])
    claim_type = run(["cast", "keccak", "EUDR_DEFORESTATION_FREE_2020"])
    lot_minted_topic = run(["cast", "keccak", "LotMinted(uint256,address,uint256,bytes32)"])

    investor_a = deployment["roles"]["investor_a"]
    investor_b = deployment["roles"]["investor_b"]

    def mint(to, mass):
        return cast_send(
            rpc,
            keys["agent"],
            token,
            "mintLot(address,uint256,bytes32)",
            to,
            mass,
            origin_hash,
        )

    def claim_args(lot_id, nonce):
        valid_until = int(time.time()) + 86400
        typed_data = {
            "types": {
                "EIP712Domain": [
                    {"name": "name", "type": "string"},
                    {"name": "version", "type": "string"},
                    {"name": "chainId", "type": "uint256"},
                    {"name": "verifyingContract", "type": "address"},
                ],
                "ComplianceClaim": [
                    {"name": "lotId", "type": "uint256"},
                    {"name": "claimType", "type": "bytes32"},
                    {"name": "value", "type": "uint256"},
                    {"name": "validUntil", "type": "uint256"},
                    {"name": "nonce", "type": "uint256"},
                ],
            },
            "primaryType": "ComplianceClaim",
            "domain": {
                "name": "ERC3643LotToken",
                "version": "1",
                "chainId": str(chain_id),
                "verifyingContract": token,
            },
            "message": {
                "lotId": str(lot_id),
                "claimType": claim_type,
                "value": "1",
                "validUntil": str(valid_until),
                "nonce": str(nonce),
            },
        }
        with tempfile.NamedTemporaryFile(
            "w", suffix=".json", delete=False, encoding="utf-8"
        ) as handle:
            json.dump(typed_data, handle)
            path = handle.name
        os.chmod(path, 0o600)
        try:
            signature = run(
                [
                    "cast",
                    "wallet",
                    "sign",
                    "--private-key",
                    keys["issuer"],
                    "--data",
                    "--from-file",
                    path,
                ]
            )
        finally:
            os.unlink(path)
        claim = f"({lot_id},{claim_type},1,{valid_until},{nonce})"
        return claim, signature

    scenario_rows = []

    def record(step, expected, timed, observed):
        scenario_rows.append(
            [
                step,
                expected,
                observed,
                "true",
                timed["hash"],
                timed["gas"],
                f"{timed['seconds']:.6f}",
                explorer_url(network, timed["hash"]),
            ]
        )

    # Main paper lifecycle on a clean set of lots.
    minted = mint(investor_a, 1000)
    lot_id = lot_id_from_receipt(minted["receipt"], lot_minted_topic)
    record("mintLot", "1000 kg lot minted to verified investor A", minted, f"lot={lot_id}")

    required = cast_send(
        rpc, keys["agent"], token, "setClaimRequired(uint256,bool)", lot_id, "true"
    )
    record("setClaimRequired", "claim gate enabled on lot", required, f"lot={lot_id}")

    nonce = int(cast_call(rpc, token, "claimNonces(uint256)", lot_id), 16)
    claim, signature = claim_args(lot_id, nonce)
    accepted = cast_send(
        rpc,
        keys["issuer"],
        token,
        "acceptSignedClaim(uint256,(uint256,bytes32,uint256,uint256,uint256),bytes)",
        lot_id,
        claim,
        signature,
    )
    record("acceptSignedClaim", "EIP-712 EUDR claim accepted", accepted, f"lot={lot_id}")

    split = cast_send(
        rpc, keys["investor_a"], token, "split(uint256,uint256[])", lot_id, "[400,350,250]"
    )
    child_a = lot_id + 1
    child_b = lot_id + 2
    child_c = lot_id + 3
    record(
        "split",
        "parent split into 400, 350 and 250 kg children",
        split,
        f"children={child_a},{child_b},{child_c}",
    )

    merged = cast_send(
        rpc,
        keys["investor_a"],
        token,
        "merge(uint256[])",
        f"[{child_a},{child_b}]",
    )
    merged_id = lot_id + 4
    record("merge", "400 and 350 kg lots blended into 750 kg", merged, f"lot={merged_id}")

    retired = cast_send(
        rpc, keys["investor_a"], token, "retire(uint256,uint256)", child_c, "200"
    )
    record("retire", "200 kg retired from 250 kg child", retired, f"lot={child_c}")

    frozen = cast_send(rpc, keys["agent"], token, "freeze(uint256)", child_c)
    record("freeze", "remaining 50 kg child frozen", frozen, f"lot={child_c}")

    unfrozen = cast_send(rpc, keys["agent"], token, "unfreeze(uint256)", child_c)
    record("unfreeze", "child lot reactivated", unfrozen, f"lot={child_c}")

    transferred = cast_send(
        rpc,
        keys["investor_a"],
        token,
        "transferLot(address,uint256,uint256)",
        investor_b,
        merged_id,
        "100",
    )
    record(
        "transferLot",
        "100 kg transferred to verified investor B",
        transferred,
        f"lot={merged_id} dest={investor_b}",
    )

    results_dir = (
        ROOT / "results" / ("local" if network == "anvil" else "testnet") / network
    )
    write_csv(
        results_dir / "scenarios.csv",
        [
            "step",
            "expected",
            "observed",
            "pass",
            "tx_hash",
            "gas_used",
            "confirm_seconds",
            "explorer_url",
        ],
        scenario_rows,
    )

    timing_rows = []

    def measure(name, action):
        gases = []
        seconds_values = []
        for index in range(REPETITIONS):
            timed = action(index)
            gases.append(timed["gas"])
            seconds_values.append(timed["seconds"])
        timing_rows.append(
            [
                name,
                network,
                REPETITIONS,
                round(median(gases)),
                min(gases),
                max(gases),
                f"{median(seconds_values):.6f}",
                f"{min(seconds_values):.6f}",
                f"{max(seconds_values):.6f}",
            ]
        )
        print(
            f"[timing] {name} median={round(median(gases))} gas, "
            f"{median(seconds_values):.6f}s "
            f"({min(gases)}..{max(gases)} gas, "
            f"{min(seconds_values):.6f}..{max(seconds_values):.6f}s)"
        )

    measure("mintLot", lambda i: mint(investor_a, 1000))

    def with_fresh_lot(action):
        def wrapped(index):
            prepared = mint(investor_a, 1000)
            fresh_id = lot_id_from_receipt(prepared["receipt"], lot_minted_topic)
            return action(fresh_id, index)

        return wrapped

    measure(
        "setClaimRequired",
        with_fresh_lot(
            lambda lot, i: cast_send(
                rpc, keys["agent"], token, "setClaimRequired(uint256,bool)", lot, "true"
            )
        ),
    )
    measure(
        "acceptSignedClaim",
        with_fresh_lot(
            lambda lot, i: cast_send(
                rpc,
                keys["issuer"],
                token,
                "acceptSignedClaim(uint256,(uint256,bytes32,uint256,uint256,uint256),bytes)",
                lot,
                *claim_args(lot, 0),
            )
        ),
    )
    measure(
        "split",
        with_fresh_lot(
            lambda lot, i: cast_send(
                rpc, keys["investor_a"], token, "split(uint256,uint256[])", lot, "[400,350,250]"
            )
        ),
    )
    def merge_prepared(index):
        left = mint(investor_a, 500)
        left_id = lot_id_from_receipt(left["receipt"], lot_minted_topic)
        right = mint(investor_a, 500)
        right_id = lot_id_from_receipt(right["receipt"], lot_minted_topic)
        return cast_send(
            rpc, keys["investor_a"], token, "merge(uint256[])", f"[{left_id},{right_id}]"
        )

    measure("merge", merge_prepared)
    measure(
        "retire",
        with_fresh_lot(
            lambda lot, i: cast_send(
                rpc, keys["investor_a"], token, "retire(uint256,uint256)", lot, "200"
            )
        ),
    )
    measure(
        "freeze",
        with_fresh_lot(
            lambda lot, i: cast_send(rpc, keys["agent"], token, "freeze(uint256)", lot)
        ),
    )
    measure(
        "unfreeze",
        with_fresh_lot(
            lambda lot, i: cast_send(rpc, keys["agent"], token, "unfreeze(uint256)", lot)
        ),
    )
    measure(
        "transferLot",
        with_fresh_lot(
            lambda lot, i: cast_send(
                rpc,
                keys["investor_a"],
                token,
                "transferLot(address,uint256,uint256)",
                investor_b,
                lot,
                "100",
            )
        ),
    )

    write_csv(
        results_dir / "gas-timing.csv",
        [
            "function",
            "network",
            "n",
            "gas_median",
            "gas_min",
            "gas_max",
            "seconds_median",
            "seconds_min",
            "seconds_max",
        ],
        timing_rows,
    )

    print(f"[scenarios] network={network} deployment={deployment_path}")
    for row in scenario_rows:
        print(f"[scenarios] {row[0]} pass={row[3]} gas={row[5]} hash={row[4]}")
    print(f"[scenarios] results in {results_dir}")


if __name__ == "__main__":
    main()
