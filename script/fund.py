#!/usr/bin/env python3
"""Fund the six testnet wallets on Ethereum Sepolia and bridge ETH to Arbitrum Sepolia.

Live execution requires --live. With --dry-run the script only prints the plan,
so it is safe to run without funded wallets. No private key is ever printed.

The deployer receives about 0.6 Sepolia ETH from the zakat admin wallet. The
defaults spend 0.08 ETH and leave room to deploy on both networks. Override
SEPOLIA_FUND_AMOUNT and ARBITRUM_BRIDGE_AMOUNT if needed, keep the total below 0.6.

TESTNET ONLY. Never send real funds to these addresses.
"""

import argparse
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Delayed Inbox for Arbitrum Sepolia on Ethereum Sepolia.
# Source: https://docs.arbitrum.io/arbitrum-essentials/reference/contract-addresses
# Table "Cross-chain messaging contracts", column "Arbitrum Sepolia", row "Delayed Inbox".
INBOX_ADDRESS = "0xaAe29B0366299461418F5324a79Afc425BE5ae21"
INBOX_SIGNATURE = "depositEth(address)"

ENV_KEY_FOR_ROLE = {
    "admin": "PRIVATE_KEY_ADMIN",
    "agent": "PRIVATE_KEY_AGENT",
    "issuer": "PRIVATE_KEY_ISSUER",
    "compliance": "PRIVATE_KEY_COMPLIANCE",
    "investor_a": "PRIVATE_KEY_INVESTOR_A",
    "investor_b": "PRIVATE_KEY_INVESTOR_B",
}

L1_RPC = os.environ.get("SEPOLIA_RPC_URL", "https://rpc.sepolia.org")
L2_RPC = os.environ.get("ARBITRUM_SEPOLIA_RPC_URL", "https://sepolia-rollup.arbitrum.io/rpc")


def run(cmd):
    return subprocess.run(
        cmd, check=True, capture_output=True, text=True, timeout=120
    ).stdout.strip()


def load_env():
    values = {}
    path = ROOT / ".env"
    if not path.exists():
        raise SystemExit("[fund] .env not found, run script/gen-wallets.sh first")
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            name, value = line.split("=", 1)
            values[name.strip()] = value.strip()
    return values


def wei(amount):
    return str(int(float(amount) * 10**18))


def balance(rpc, address):
    raw = run(["cast", "balance", address, "--rpc-url", rpc])
    try:
        return float(raw.split()[0])
    except (ValueError, IndexError):
        return 0.0


def print_balances(phase, addresses):
    for role, address in addresses.items():
        l1 = balance(L1_RPC, address)
        l2 = balance(L2_RPC, address)
        print(f"[fund] {phase} {role} {address} sepolia={l1:.6f} arbitrumSepolia={l2:.6f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true", help="print the plan only")
    parser.add_argument("--live", action="store_true", help="required to send transactions")
    parser.add_argument("--fund-amount", default=os.environ.get("SEPOLIA_FUND_AMOUNT", "0.01"))
    parser.add_argument("--bridge-amount", default=os.environ.get("ARBITRUM_BRIDGE_AMOUNT", "0.005"))
    args = parser.parse_args()

    if not args.dry_run and not args.live:
        raise SystemExit("[fund] pass --dry-run or --live, this script never sends by default")

    env = load_env()
    keys = {}
    addresses = {}
    for role, env_name in ENV_KEY_FOR_ROLE.items():
        value = env.get(env_name, "")
        if not value or value.startswith("<"):
            raise SystemExit(f"[fund] {env_name} is missing from .env")
        keys[role] = value
        addresses[role] = run(["cast", "wallet", "address", "--private-key", value])

    print(f"[fund] mode={'dry-run' if args.dry_run else 'live'} inbox={INBOX_ADDRESS}")
    print(f"[fund] inbox source: https://docs.arbitrum.io/arbitrum-essentials/reference/contract-addresses")
    for role, address in addresses.items():
        print(f"[fund] role={role} address={address}")
    print(
        f"[fund] plan: admin sends {args.fund_amount} ETH on Ethereum Sepolia to "
        + ", ".join(role for role in addresses if role != "admin")
    )
    print(
        f"[fund] plan: each role calls {INBOX_SIGNATURE} with {args.bridge_amount} ETH "
        "to bridge to Arbitrum Sepolia"
    )

    if args.dry_run:
        return

    print_balances("before", addresses)
    fund_wei = wei(args.fund_amount)
    bridge_wei = wei(args.bridge_amount)

    for role, address in addresses.items():
        if role == "admin":
            continue
        tx = run(
            [
                "cast",
                "send",
                "--rpc-url",
                L1_RPC,
                "--private-key",
                keys["admin"],
                address,
                "--value",
                fund_wei,
                "--json",
            ]
        )
        print(f"[fund] sepolia admin -> {role} tx={tx}")

    for role, address in addresses.items():
        tx = run(
            [
                "cast",
                "send",
                "--rpc-url",
                L1_RPC,
                "--private-key",
                keys[role],
                INBOX_ADDRESS,
                INBOX_SIGNATURE,
                address,
                "--value",
                bridge_wei,
                "--json",
            ]
        )
        print(f"[fund] bridge {role} tx={tx}")

    print_balances("after", addresses)


if __name__ == "__main__":
    main()
