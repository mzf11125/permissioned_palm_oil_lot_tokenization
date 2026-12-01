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
        "std_key": "ERC1155",
        "contract": "ERC1155LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC1155LotToken.sol", "ERC1155LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc1155", "ERC1155LotToken.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
        ],
    },
    {
        "standard": "ERC-1400 Partitioned",
        "std_key": "ERC1400",
        "contract": "ERC1400LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC1400LotToken.sol", "ERC1400LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc1400", "ERC1400LotToken.sol"),
            os.path.join(SRC_DIR, "standards", "erc1400", "ERC1400TokensValidator.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
            os.path.join(SRC_DIR, "interfaces", "IERC1400Lot.sol"),
        ],
    },
    {
        "standard": "ERC-3643 (3643 style, simplified)",
        "std_key": "ERC3643",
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
    },
    {
        "standard": "ERC-7518 (7518 style, simplified)",
        "std_key": "ERC7518",
        "contract": "ERC7518LotToken",
        "json_path": os.path.join(OUT_DIR, "ERC7518LotToken.sol", "ERC7518LotToken.json"),
        "src_files": [
            os.path.join(SRC_DIR, "standards", "erc7518", "ERC7518LotToken.sol"),
            os.path.join(SRC_DIR, "standards", "erc7518", "ComplianceVoucherValidator.sol"),
            os.path.join(SRC_DIR, "common", "LotTokenBase.sol"),
            os.path.join(SRC_DIR, "interfaces", "ILotToken.sol"),
            os.path.join(SRC_DIR, "interfaces", "IERC7518Lot.sol"),
        ],
    },
]

# Run deployment and onboarding gas tests
deploy_cmd = ["forge", "test", "--match-path", "test/benchmark/DeploymentGas.t.sol", "-vvvv"]
deploy_res = subprocess.run(deploy_cmd, cwd=ROOT_DIR, stdout=subprocess.PIPE, text=True, check=True)
deploy_logs = deploy_res.stdout

deploy_pattern = re.compile(r'emit DeploymentGas\(contractType:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')
fullstack_pattern = re.compile(r'emit FullStackDeploymentGas\(standard:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')
onboard_pattern = re.compile(r'emit OnboardingGas\(standard:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')

deploy_gas_map = {name: int(gas) for name, gas in deploy_pattern.findall(deploy_logs)}
fullstack_gas_map = {name: int(gas) for name, gas in fullstack_pattern.findall(deploy_logs)}
onboard_gas_map = {name: int(gas) for name, gas in onboard_pattern.findall(deploy_logs)}

size_rows = []
for spec in contract_specs:
    with open(spec["json_path"]) as f:
        artifact = json.load(f)
    hex_code = artifact["deployedBytecode"]["object"]
    if hex_code.startswith("0x"):
        hex_code = hex_code[2:]
    bytecode_size = len(hex_code) // 2
    headroom = EIP170_LIMIT - bytecode_size

    total_loc = 0
    for path in spec["src_files"]:
        if os.path.exists(path):
            with open(path) as sf:
                total_loc += sum(1 for line in sf if line.strip())

    contract_name = spec["contract"]
    std_key = spec["std_key"]
    token_dep_gas = deploy_gas_map.get(contract_name, 0)
    fullstack_dep_gas = fullstack_gas_map.get(std_key, token_dep_gas)
    onboard_gas = onboard_gas_map.get(std_key, 0)

    size_rows.append({
        "Standard": spec["standard"],
        "Contract": contract_name,
        "DeployedBytecodeBytes": bytecode_size,
        "EIP170HeadroomBytes": headroom,
        "TokenDeploymentGas": token_dep_gas,
        "FullStackDeploymentGas": fullstack_dep_gas,
        "ParticipantOnboardingGas": onboard_gas,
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
            "TokenDeploymentGas",
            "FullStackDeploymentGas",
            "ParticipantOnboardingGas",
            "LOC",
        ],
    )
    writer.writeheader()
    writer.writerows(size_rows)

print(f"Generated {size_csv_path}")

# 2. Run Isolated Operation Gas Benchmarks (--isolate)
bench_cmd = ["forge", "test", "--isolate", "--match-path", "test/benchmark/GasBenchmark.t.sol", "-vvvv"]
bench_res = subprocess.run(bench_cmd, cwd=ROOT_DIR, stdout=subprocess.PIPE, text=True, check=True)
bench_logs = bench_res.stdout

cold_pattern = re.compile(r'emit GasResult\(standard:\s*\"([^\"]+)\",\s*operation:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')
warm_pattern = re.compile(r'emit GasResultWarm\(standard:\s*\"([^\"]+)\",\s*operation:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')
shape_pattern = re.compile(r'emit GasResultShape\(standard:\s*\"([^\"]+)\",\s*operation:\s*\"([^\"]+)\",\s*shape:\s*\"([^\"]+)\",\s*gasUsed:\s*(\d+)')

cold_data = {}
for std, op, gas in cold_pattern.findall(bench_logs):
    cold_data.setdefault(op, {})[std] = int(gas)

warm_data = {}
for std, op, gas in warm_pattern.findall(bench_logs):
    warm_data.setdefault(op, {})[std] = int(gas)

shape_data = {}
for std, op, shape, gas in shape_pattern.findall(bench_logs):
    shape_data.setdefault(f"{op}_{shape}", {})[std] = int(gas)

ordered_ops = [
    # Cold baseline operations (Shape 1 - Standard 1000 kg)
    ("mintLot", "mintLot (Shape 1: 1000 kg, cold)"),
    ("split", "split (Shape 1: 1 -> 3 child lots: 400, 350, 250, cold)"),
    ("merge", "merge (Shape 1: 2 lots: 600 + 400 -> 1000 kg, cold)"),
    ("retire", "retire (Shape 1: 200 kg consumed, cold)"),
    ("freeze", "freeze (lot immobilisation, cold)"),
    ("unfreeze", "unfreeze (lot reactivation, cold)"),
    ("transferVerified", "transferLot (to verified holder, cold)"),
    ("acceptSignedClaim", "acceptSignedClaim (EIP-712 compliance claim, cold)"),
    # Warm operations
    ("mintLot_warm", "mintLot (Shape 1: warm repeat)"),
    ("split_warm", "split (Shape 1: warm repeat)"),
    ("merge_warm", "merge (Shape 1: warm repeat)"),
    ("retire_warm", "retire (Shape 1: warm repeat)"),
    ("freeze_warm", "freeze (warm repeat)"),
    ("unfreeze_warm", "unfreeze (warm repeat)"),
    ("transferVerified_warm", "transferLot (warm repeat)"),
    ("acceptSignedClaim_warm", "acceptSignedClaim (warm repeat)"),
    # Multi-shape lot profiles
    ("split_Shape2_5split", "split (Shape 2: 1 -> 5 child lots of 1000 kg)"),
    ("merge_Shape2_3merge", "merge (Shape 2: 3 lots of 1000 kg -> 3000 kg)"),
    ("split_Shape3_2split", "split (Shape 3: 1 -> 2 child lots of 5000 kg)"),
    ("merge_Shape3_4merge", "merge (Shape 3: 4 lots of 2500 kg -> 10000 kg)"),
]

gas_rows = []
for op_key, op_desc in ordered_ops:
    if op_key.endswith("_warm"):
        base_op = op_key.replace("_warm", "")
        rec = warm_data.get(base_op, {})
    elif "_Shape" in op_key:
        rec = shape_data.get(op_key, {})
    else:
        rec = cold_data.get(op_key, {})

    gas_rows.append({
        "Operation": op_desc,
        "ERC1155": rec.get("ERC1155", 0),
        "ERC1400": rec.get("ERC1400", 0),
        "ERC3643": rec.get("ERC3643", 0),
        "ERC7518": rec.get("ERC7518", 0),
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
