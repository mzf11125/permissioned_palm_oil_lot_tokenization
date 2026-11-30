#!/usr/bin/env python3
"""Re-run the harness gas tests with forge --isolate (each top-level call is its own transaction,
so cold storage/accounts and clean SSTORE originals apply) and write results/eval/gas-isolated.csv.
Usage: python3 eval/gas_isolated.py   (run from repo root; writes only under results/eval)"""
import csv, os, re, subprocess
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = subprocess.run(["forge", "test", "--isolate", "--match-path", "test/benchmark/GasBenchmark.t.sol",
                      "--out", "results/eval/out-iso", "--cache-path", "results/eval/cache-iso", "-vvvv"],
                     cwd=ROOT, stdout=subprocess.PIPE, text=True, check=True).stdout
pat = re.compile(r'emit GasResult\(standard:\s*"([^"]+)",\s*operation:\s*"([^"]+)",\s*gasUsed:\s*(\d+)')
d = {}
for s, o, g in pat.findall(out):
    d.setdefault(o, {})[s] = int(g)
ops = ["mintLot", "split", "merge", "retire", "freeze", "unfreeze", "transferVerified", "acceptSignedClaim"]
os.makedirs(os.path.join(ROOT, "results/eval"), exist_ok=True)
with open(os.path.join(ROOT, "results/eval/gas-isolated.csv"), "w", newline="") as f:
    w = csv.writer(f); w.writerow(["Operation", "ERC1155", "ERC1400", "ERC3643", "ERC7518"])
    for o in ops:
        w.writerow([o] + [d.get(o, {}).get(k, 0) for k in ["ERC1155", "ERC1400", "ERC3643", "ERC7518"]])
print(open(os.path.join(ROOT, "results/eval/gas-isolated.csv")).read())
