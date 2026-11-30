#!/usr/bin/env python3
import json
import os
import re
import subprocess
import csv

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
RESULTS_DIR = os.path.join(ROOT_DIR, "results")
OUT_DIR = os.path.join(ROOT_DIR, "out")
SRC_DIR = os.path.join(ROOT_DIR, "src")

os.makedirs(RESULTS_DIR, exist_ok=True)

# 1. Measure Contract Sizes, Headroom, Deployment Gas, and LOC
EIP170_LIMIT = 24576

contract_specs = [
    {
        "standard": "ERC-1155 Baseline",
        "contract": "ERC1155LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC1155LotToken.sol", "ERC1155LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc1155", "ERC1155LotToken.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
        ],
        "deploy_test": "test_Deploy_ERC1155",
    },
    {
        "standard": "ERC-1400 Partitioned",
        "contract": "ERC1400LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC1400LotToken.sol", "ERC1400LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc1400", "ERC1400LotToken.sol"),
            os.path.join(SRC_DIR, "standards", "erc1400", "ERC1400TokensValidator.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
            os.path.join(SRC_DIR, "interfaces", "IERC1400Lot.sol"),
        ],
        "deploy_test": "test_Deploy_ERC1400",
    },
    {
        "standard": "ERC-3643 T-REX",
        "contract": "ERC3643LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC3643LotToken.sol", "ERC3643LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc3643", "ERC3643LotToken.sol"),
            os.path.join(SRC_DIR, "standards", "erc3643", "IdentityRegistry.sol"),
            os.path.join(SRC_DIR, "standards", "erc3643", "Compliance.sol"),
            os.path.join(SRC_DIR, "standards", "erc3643", "OnchainID.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
            os.path.join(SRC_DIR, "interfaces", "IERC3643Lot.sol"),
            os.path.join(SRC_DIR, "interfaces", "IIdentityRegistry.sol"),
            os.path.join(SRC_DIR, "interfaces", "ICompliance.sol"),
            os.path.join(SRC_DIR, "interfaces", "IIdentity.sol"),
        ],
        "deploy_test": "test_Deploy_ERC3643",
    },
    {
        "standard": "ERC-7518 DyCIST",
        "contract": "ERC7518LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC7518LotToken.sol", "ERC7518LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc7518", "ERC7518LotToken.sol"),
            os.path.join(SRC_DIR, "standards", "erc7518", "ComplianceVoucherValidator.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
            os.path.join(SRC_DIR, "interfaces", "IERC7518Lot.sol"),
        ],
        "deploy_test": "test_Deploy_ERC7518",
    },
]

# Run deployment gas test
deploy_cmd = ["forge", "test", "--match-path", "test/benchmark/DeploymentGas.t.sol", "-vvvv"]
deploy_res = subprocess.run(deploy_cmd, cwd=ROOT_DIR, stdout=subprocess.PIPE, text=True, check=True)
deploy_logs = deploy_res.stdout

# Pattern for emit DeploymentGas(contractType: "...", gasUsed: 12345)
deploy_pattern = re.compile(r'emit DeploymentGas\(contractType:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')
deploy_gas_map = {name: int(gas) for name, gas in deploy_pattern.findall(deploy_logs)}

size_rows = []
for spec in contract_specs:
    with open(spec["json_path"]) as f:
        artifact = json.load(f)
    hex_code = artifact["deployedBytecode"]["object"]
    if hex_code.startswith("0x"):
        hex_code = hex_code[2:]
    bytecode_size = len(hex_code) // 2
    headroom = EIP170_LIMIT - bytecode_size

    # Calculate LOC (non-empty lines across dedicated source files)
    total_loc = 0
    for path in spec["src_files"]:
        if os.path.exists(path):
            with open(path) as sf:
                total_loc += sum(1 for line in sf if line.strip())

    contract_name = spec["contract"]
    dep_gas = deploy_gas_map.get(contract_name, 0)

    size_rows.append({
        "Standard": spec["standard"],
        "Contract": contract_name,
        "DeployedBytecodeBytes": bytecode_size,
        "EIP170HeadroomBytes": headroom,
        "DeploymentGas": dep_gas,
        "LOC": total_loc,
    })

size_csv_path = os.path.join(RESULTS_DIR, "size.csv")
with open(size_csv_path, "w", newline="") as f:
    writer = csv.DictWriter(
        f,
        fieldnames=[
            "Standard",
            "Contract",
            "DeployedBytecodeBytes",
            "EIP170HeadroomBytes",
            "DeploymentGas",
            "LOC",
        ],
    )
    writer.writeheader()
    writer.writerows(size_rows)

print(f"Generated {size_csv_path}")

# 2. Run Operation Gas Benchmarks and Produce results/gas.csv
bench_cmd = ["forge", "test", "--match-path", "test/benchmark/GasBenchmark.t.sol", "-vvvv"]
bench_res = subprocess.run(bench_cmd, cwd=ROOT_DIR, stdout=subprocess.PIPE, text=True, check=True)
bench_logs = bench_res.stdout

gas_pattern = re.compile(
    r'emit GasResult\(standard:\s*\"([^\"]+)\",\s*operation:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)'
)
gas_matches = gas_pattern.findall(bench_logs)

gas_data = {}
for std, op, gas in gas_matches:
    if op not in gas_data:
        gas_data[op] = {}
    gas_data[op][std] = int(gas)

ordered_ops = [
    ("mintLot", "mintLot (1000 kg lot creation)"),
    ("split", "split (1 parent -> 3 child lots: 400, 350, 250)"),
    ("merge", "merge (2 lots: 600 + 400 -> 1000 kg)"),
    ("retire", "retire (200 kg consumed)"),
    ("freeze", "freeze (lot immobilisation)"),
    ("unfreeze", "unfreeze (lot reactivation)"),
    ("transferVerified", "transferLot (to verified holder)"),
    ("acceptSignedClaim", "acceptSignedClaim (EIP-712 external compliance claim)"),
]

gas_rows = []
for op_key, op_desc in ordered_ops:
    op_record = gas_data.get(op_key, {})
    gas_rows.append({
        "Operation": op_desc,
        "ERC1155": op_record.get("ERC1155", 0),
        "ERC1400": op_record.get("ERC1400", 0),
        "ERC3643": op_record.get("ERC3643", 0),
        "ERC7518": op_record.get("ERC7518", 0),
    })

gas_csv_path = os.path.join(RESULTS_DIR, "gas.csv")
with open(gas_csv_path, "w", newline="") as f:
    writer = csv.DictWriter(
        f,
        fieldnames=["Operation", "ERC1155", "ERC1400", "ERC3643", "ERC7518"],
    )
    writer.writeheader()
    writer.writerows(gas_rows)

print(f"Generated {gas_csv_path}")

# 3. Update forge snapshot
snap_cmd = ["forge", "snapshot", "--match-path", "test/benchmark/GasBenchmark.t.sol"]
subprocess.run(snap_cmd, cwd=ROOT_DIR, check=True)
print("Updated .gas-snapshot")
