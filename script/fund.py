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
from decimal import Decimal
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Delayed Inbox for Arbitrum Sepolia on Ethereum Sepolia.
# Source: https://docs.arbitrum.io/arbitrum-essentials/reference/contract-addresses
# Table "Cross-chain messaging contracts", column "Arbitrum Sepolia", row "Delayed Inbox".
INBOX_ADDRESS = "0xaAe29B0366299461418F5324a79Afc425BE5ae21"
INBOX_SIGNATURE = "depositEth()"
MAINNET_CHAIN_IDS = {1, 42161}
SEPOLIA_CHAIN_ID = 11155111
ARBITRUM_SEPOLIA_CHAIN_ID = 421614

ENV_KEY_FOR_ROLE = {
    "admin": "PRIVATE_KEY_ADMIN",
    "agent": "PRIVATE_KEY_AGENT",
    "issuer": "PRIVATE_KEY_ISSUER",
    "compliance": "PRIVATE_KEY_COMPLIANCE",
    "investor_a": "PRIVATE_KEY_INVESTOR_A",
    "investor_b": "PRIVATE_KEY_INVESTOR_B",
}

DEFAULT_L1_RPC = "https://ethereum-sepolia-rpc.publicnode.com"
DEFAULT_L2_RPC = "https://sepolia-rollup.arbitrum.io/rpc"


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
    return str(int(Decimal(str(amount)) * Decimal(10**18)))


def resolve_rpcs(env):
    l1_rpc = os.environ.get("SEPOLIA_RPC_URL") or env.get("SEPOLIA_RPC_URL") or DEFAULT_L1_RPC
    l2_rpc = (
        os.environ.get("ARBITRUM_SEPOLIA_RPC_URL")
        or env.get("ARBITRUM_SEPOLIA_RPC_URL")
        or DEFAULT_L2_RPC
    )
    return l1_rpc, l2_rpc


def assert_testnet_chain(rpc, expected_chain_id, label):
    chain_id = int(run(["cast", "chain-id", "--rpc-url", rpc]), 10)
    if chain_id in MAINNET_CHAIN_IDS:
        raise SystemExit(f"[fund] refusing mainnet chainId {chain_id} on {label}")
    if chain_id != expected_chain_id:
        raise SystemExit(
            f"[fund] unexpected chainId {chain_id} on {label}, expected {expected_chain_id}"
        )
    return chain_id


def balance(rpc, address):
    raw = run(["cast", "balance", address, "--rpc-url", rpc])
    try:
        return float(raw.split()[0])
    except (ValueError, IndexError):
        return 0.0


def print_balances(phase, addresses, l1_rpc, l2_rpc):
    for role, address in addresses.items():
        l1 = balance(l1_rpc, address)
        l2 = balance(l2_rpc, address)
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
    l1_rpc, l2_rpc = resolve_rpcs(env)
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
        "to bridge to Arbitrum Sepolia (credited to caller on L2)"
    )

    if args.dry_run:
        return

    assert_testnet_chain(l1_rpc, SEPOLIA_CHAIN_ID, "Ethereum Sepolia")
    assert_testnet_chain(l2_rpc, ARBITRUM_SEPOLIA_CHAIN_ID, "Arbitrum Sepolia")

    print_balances("before", addresses, l1_rpc, l2_rpc)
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
                l1_rpc,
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
                l1_rpc,
                "--private-key",
                keys[role],
                INBOX_ADDRESS,
                INBOX_SIGNATURE,
                "--value",
                bridge_wei,
                "--json",
            ]
        )
        print(f"[fund] bridge {role} tx={tx}")

    print_balances("after", addresses, l1_rpc, l2_rpc)


if __name__ == "__main__":
    main()
