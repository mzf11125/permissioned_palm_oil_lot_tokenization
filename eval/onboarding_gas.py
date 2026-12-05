#!/usr/bin/env python3
"""Re-run the isolated participant onboarding measurement and write results/eval/onboarding-gas.txt.

Usage: python3 eval/onboarding_gas.py   (run from repo root; writes only results/eval/onboarding-gas.txt)
"""
import datetime
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESULT = os.path.join(ROOT, "results", "eval", "onboarding-gas.txt")
COMMAND = "FOUNDRY_CONFIG=eval/foundry.toml forge test --isolate --match-path eval/test/Onboarding.t.sol -vvvv"

for dependency in ("forge-std", "openzeppelin-contracts"):
    if not os.path.isdir(os.path.join(ROOT, "lib", dependency)):
        sys.exit(
            "missing dependency: lib/%s is not present. Install prerequisites first:\n"
            "  forge install foundry-rs/forge-std@v1.16.2 OpenZeppelin/openzeppelin-contracts@v5.1.0" % dependency
        )

environment = os.environ.copy()
environment["FOUNDRY_CONFIG"] = "eval/foundry.toml"
process = subprocess.run(
    [
        "forge", "test", "--isolate",
        "--match-path", "eval/test/Onboarding.t.sol", "-vvvv",
    ],
    cwd=ROOT,
    env=environment,
    stdout=subprocess.PIPE,
    stderr=subprocess.STDOUT,
    text=True,
)
if process.returncode != 0:
    sys.exit("forge test failed with exit code %d:\n%s" % (process.returncode, process.stdout))

events = re.findall(
    r'emit Onboard\(standard:\s*"([^"]+)",\s*step:\s*"([^"]+)",\s*gas:\s*(\d+)',
    process.stdout,
)
if not events:
    sys.exit("forge test produced no Onboard events:\n" + process.stdout)

lines = [
    "Command: " + COMMAND,
    "Date: " + datetime.date.today().isoformat(),
    "",
    "Onboard events (full forge output):",
    process.stdout.rstrip(),
    "",
    "Parsed Onboard events:",
]
for standard, step, gas in events:
    lines.append("%s | %s | %s" % (standard, step, gas))
if not any(standard == "ERC1155" for standard, _, _ in events):
    lines.append("ERC1155 | no onboarding step in eval/test/Onboarding.t.sol | 0")

with open(RESULT, "w", encoding="utf-8") as handle:
    handle.write("\n".join(lines) + "\n")

print(open(RESULT, encoding="utf-8").read())
