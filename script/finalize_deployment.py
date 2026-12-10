#!/usr/bin/env python3
"""Merge forge broadcast transaction hashes into a deployment JSON file.

Deploy.s.sol writes addresses, block, compiler and commit to the JSON file.
Forge writes the signed transaction hashes to broadcast/Deploy.s.sol/<chain>/run-latest.json.
This helper copies those CREATE hashes into the deployment record so one file
holds addresses, tx hashes, block, compiler and commit.
"""

import argparse
import json
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("broadcast_file", type=Path)
    parser.add_argument("deployment_file", type=Path)
    args = parser.parse_args()

    broadcast = json.loads(args.broadcast_file.read_text(encoding="utf-8"))
    deployment = json.loads(args.deployment_file.read_text(encoding="utf-8"))

    hashes = {}
    for tx in broadcast.get("transactions", []):
        name = tx.get("contractName")
        tx_hash = tx.get("hash")
        # A contract can appear in several calls, for example setAgent after
        # creation. Only the CREATE transaction is the deployment tx hash.
        if name and tx_hash and tx.get("transactionType") == "CREATE":
            hashes[name] = tx_hash

    receipts = {
        receipt.get("transactionHash"): receipt
        for receipt in broadcast.get("receipts", [])
        if receipt.get("transactionHash")
    }
    deployment["tx_hashes"] = hashes
    primary = "ERC3643LotToken"
    if primary in hashes:
        deployment["primary_deploy_tx"] = hashes[primary]
        receipt = receipts.get(hashes[primary])
        if receipt:
            deployment["block"] = int(receipt["blockNumber"], 0)
            deployment["primary_deploy_gas_used"] = int(receipt["gasUsed"], 0)

    args.deployment_file.write_text(
        json.dumps(deployment, indent=2, sort_keys=True) + "\n", encoding="utf-8"
    )
    print(f"[finalize] wrote {len(hashes)} tx hashes to {args.deployment_file}")


if __name__ == "__main__":
    main()
