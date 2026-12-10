#!/usr/bin/env python3
"""End to end geospatial claim gate run on a real EVM chain.

For each of the six real corpus plots in script/geospatial_commit.py:
  1. run the companion Paper B verifier on the committed real layers (loss, forest baseline,
     protected areas, supported region) through script/geospatial_verdicts.mjs,
  2. mint two lots per plot, bind each lot to the plot commitment, require a claim,
  3. build and sign the exact GeospatialClaim EIP-712 payload the token verifies, using a fresh
     testnet verifier key stored only in .env and ~/.config/tawf-secrets/palm-oil-testnet.env,
  4. submit the claim (Review is rejected by the token, Fail is recorded and freezes the lot,
     Pass opens the gate, invalid geometry is rejected off chain before any signature is made),
  5. attempt transferLot, split, merge and retire, plus the generic claim, flagged retire,
     Fail freeze and flag clearing probes, and record the verdict, gate outcome, tx hash,
     gasUsed and revert reason for every operation.

Run on local anvil:
  anvil & forge build
  python3 script/geospatial_e2e.py --network anvil --out-dir results/geospatial-e2e/anvil-gatefix
Run on Arbitrum Sepolia after deploy (one command, Etherscan key pending in this session):
  python3 script/geospatial_e2e.py --network arbitrum-sepolia

Dependencies: the /tmp/opencode/palmgeo2e-venv python with web3, eth-account, pycryptodome, and node
with the companion verifier installed (npm ci in thesis-paper/prototype). No secret is printed.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

from eth_abi import decode as abi_decode
from eth_account import Account
from web3 import Web3
from web3.middleware import ExtraDataToPOAMiddleware, SignAndSendRawMiddlewareBuilder

sys.path.insert(0, str(Path(__file__).resolve().parent))
from geospatial_claims import (  # noqa: E402
    ENV_FILE,
    ROOT,
    build_claim,
    build_generic_claim,
    claim_digest,
    claim_policy,
    generic_claim_digest,
    keccak256,
    load_verifier_key,
    make_domain,
    read_env_file,
    recover_claim_signer,
    recover_generic_claim_signer,
    sign_claim,
    sign_generic_claim,
    text_hash,
    verdict_hash,
)

ANVIL_KEY = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"
PLOTS = ROOT / "results/eval/geospatial-plots.json"
DEFAULT_ANVIL_RPC = "http://127.0.0.1:8545"
GAS_LIMIT = 4_000_000
TRANSFER_AMOUNT = 10
MASS_A = 1000
MASS_B = 500


def log(message: str) -> None:
    print(f"[{datetime.now(timezone.utc).isoformat(timespec='seconds')}] {message}", flush=True)


def load_env_into_environment() -> None:
    for path in (ENV_FILE, Path.home() / ".config/tawf-secrets/palm-oil-testnet.env"):
        for key, value in read_env_file(path).items():
            os.environ.setdefault(key, value)


def rpc_url_for(network: str, explicit: str | None) -> str:
    if explicit:
        return explicit
    if network == "anvil":
        return DEFAULT_ANVIL_RPC
    if network == "sepolia":
        return os.environ.get("SEPOLIA_RPC_URL") or "https://ethereum-sepolia-rpc.publicnode.com"
    if network == "arbitrum-sepolia":
        url = os.environ.get("ARBITRUM_SEPOLIA_RPC_URL", "")
        if not url:
            raise RuntimeError("ARBITRUM_SEPOLIA_RPC_URL is empty")
        return url
    raise RuntimeError(f"unsupported network: {network}")


def explorer_tx_url(network: str, tx_hash: str) -> str:
    if not tx_hash:
        return ""
    h = tx_hash if tx_hash.startswith("0x") else f"0x{tx_hash}"
    if network == "sepolia":
        return f"https://sepolia.etherscan.io/tx/{h}"
    if network == "arbitrum-sepolia":
        return f"https://sepolia.arbiscan.io/tx/{h}"
    return ""


def deployer_key_for(network: str) -> str:
    if network == "anvil":
        return os.environ.get("ANVIL_DEPLOYER_PRIVATE_KEY", ANVIL_KEY)
    key = os.environ.get("PRIVATE_KEY_ADMIN", "")
    if not key:
        raise RuntimeError("PRIVATE_KEY_ADMIN is empty")
    return key


def artifact(name: str) -> dict:
    path = ROOT / "out" / f"{name}.sol" / f"{name}.json"
    if not path.exists():
        raise RuntimeError(f"missing artifact {path}; run forge build first")
    return json.loads(path.read_text(encoding="utf-8"))


def deploy(w3: Web3, name: str, args: tuple, sender: str) -> str:
    data = artifact(name)
    bytecode = data["bytecode"]
    if isinstance(bytecode, dict):  # Foundry artifact format
        bytecode = bytecode["object"]
    factory = w3.eth.contract(abi=data["abi"], bytecode=bytecode)
    tx_hash = factory.constructor(*args).transact({"from": sender})
    receipt = w3.eth.wait_for_transaction_receipt(tx_hash)
    if receipt["status"] != 1:
        raise RuntimeError(f"deploy of {name} reverted")
    return receipt["contractAddress"]


def contract(w3: Web3, name: str, address: str):
    data = artifact(name)
    return w3.eth.contract(address=Web3.to_checksum_address(address), abi=data["abi"])


ERROR_TABLE: dict[str, tuple[str, list[str]]] = {}


def build_error_table() -> None:
    """Selectors of every custom error in the contracts this script deploys."""
    for name in ("GeospatialClaimToken", "IdentityRegistry", "Compliance", "OnchainID"):
        for entry in artifact(name)["abi"]:
            if entry.get("type") != "error":
                continue
            types = [arg["type"] for arg in entry.get("inputs", [])]
            signature = f"{entry['name']}({','.join(types)})"
            selector = "0x" + keccak256(signature.encode())[:4].hex()
            ERROR_TABLE[selector] = (entry["name"], types)


def decode_revert(function, exc: Exception) -> str:
    """Decode a custom Solidity error from the revert data attached to a web3 exception."""
    data = None

    def find(value):
        nonlocal data
        if data:
            return
        if isinstance(value, str) and value.startswith("0x") and len(value) >= 10:
            data = value
        elif isinstance(value, (tuple, list)):
            for item in value:
                find(item)

    find(exc.args)
    if not data:
        return str(exc).strip().splitlines()[0][:300]
    selector = data[:10].lower()
    if selector in ERROR_TABLE:
        name, types = ERROR_TABLE[selector]
        try:
            values = abi_decode(types, bytes.fromhex(data[10:]))
            return f"{name}({', '.join(str(v) for v in values)})"
        except Exception:
            return name
    return f"revert {selector}"


def send(w3: Web3, function, sender: str, *, expect_success: bool) -> dict:
    """Send a tx even when it will revert, so a tx hash and gasUsed are always recorded.

    An explicit gas limit skips eth_estimateGas (which would refuse a reverting tx before it is
    sent). A read-only eth_call first gives the decoded custom error for the report.
    """
    call_error = None
    try:
        function.call({"from": sender})
    except Exception as exc:  # the expected revert reason for a blocked operation
        call_error = decode_revert(function, exc)

    tx_hash = function.transact({"from": sender, "gas": GAS_LIMIT})
    receipt = w3.eth.wait_for_transaction_receipt(tx_hash, timeout=180)
    success = receipt["status"] == 1
    if expect_success and not success:
        raise RuntimeError(f"expected success but tx reverted: {call_error}")
    tx_hex = tx_hash.hex()
    if not tx_hex.startswith("0x"):
        tx_hex = f"0x{tx_hex}"
    return {
        "tx_hash": tx_hex,
        "status": "success" if success else "reverted",
        "gas_used": int(receipt["gasUsed"]),
        "block_number": int(receipt["blockNumber"]),
        "revert_reason": None if success else call_error,
    }


def run_verifier(out_file: Path) -> dict:
    helper = ROOT / "script/eudr_verifier.py"
    proc = subprocess.run(
        [sys.executable, str(helper), str(out_file)],
        cwd=str(ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"verifier helper failed: {proc.stderr[-2000:]}")
    return json.loads(out_file.read_text(encoding="utf-8"))


def load_plots() -> dict:
    if not PLOTS.exists():
        subprocess.run([sys.executable, str(ROOT / "script/geospatial_commit.py")], cwd=str(ROOT), check=True)
    data = json.loads(PLOTS.read_text(encoding="utf-8"))
    return {row["plot_id"]: row for row in data["plots"]}


def write_csv(path: Path, fields: list[str], rows: list[dict]) -> None:
    import csv

    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, extrasaction="ignore")
        writer.writeheader()
        for row in rows:
            writer.writerow(row)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--network", default="anvil", choices=["anvil", "sepolia", "arbitrum-sepolia"])
    parser.add_argument("--rpc-url", default=None)
    parser.add_argument("--deployment", default=None, help="existing deployments/<name>.json to reuse")
    parser.add_argument("--ttl-seconds", type=int, default=3600)
    parser.add_argument("--verdicts", default=None, help="precomputed verdict JSON from geospatial_verdicts.mjs")
    parser.add_argument("--out-dir", default=None,
                        help="output directory relative to the repo root, default results/geospatial-e2e/<network>")
    args = parser.parse_args()

    load_env_into_environment()
    build_error_table()
    rpc = rpc_url_for(args.network, args.rpc_url)
    verifier_key = load_verifier_key(create_if_missing=True)
    verifier_address = Web3().eth.account.from_key(verifier_key).address
    deployer_key = deployer_key_for(args.network)
    deployer = Web3().eth.account.from_key(deployer_key).address
    log(f"network={args.network} rpc={rpc} verifier={verifier_address} deployer={deployer}")

    w3 = Web3(Web3.HTTPProvider(rpc, request_kwargs={"timeout": 30}))
    if not w3.is_connected():
        raise RuntimeError(f"cannot connect to {rpc}")
    if args.network == "anvil":
        w3.middleware_onion.inject(ExtraDataToPOAMiddleware, layer=0)
    else:
        signers = [Account.from_key(deployer_key)]
        for kname in ("PRIVATE_KEY_AGENT", "PRIVATE_KEY_INVESTOR_A", "PRIVATE_KEY_ISSUER"):
            kval = os.environ.get(kname, "")
            if kval and not kval.startswith("<"):
                signers.append(Account.from_key(kval))
        w3.middleware_onion.add(SignAndSendRawMiddlewareBuilder.build(signers))
    chain_id = w3.eth.chain_id

    out_dir = ROOT / args.out_dir if args.out_dir else ROOT / "results/geospatial-e2e" / args.network
    out_dir.mkdir(parents=True, exist_ok=True)
    verdicts_file = Path(args.verdicts) if args.verdicts else out_dir / "verdicts.json"
    if args.verdicts:
        verdicts = json.loads(verdicts_file.read_text(encoding="utf-8"))
    else:
        log("running companion verifier on the six real plots with real data layers")
        verdicts = run_verifier(verdicts_file)

    plots = load_plots()
    if args.deployment:
        deployment = json.loads(Path(args.deployment).read_text(encoding="utf-8"))
        token_address = deployment["contracts"]["GeospatialClaimToken"]
        log(f"reusing GeospatialClaimToken {token_address}")
    else:
        log("deploying IdentityRegistry, Compliance, OnchainID and GeospatialClaimToken")
        reg = deploy(w3, "IdentityRegistry", (), deployer)
        comp = deploy(w3, "Compliance", (), deployer)
        id_a = deploy(w3, "OnchainID", (), deployer)
        id_b = deploy(w3, "OnchainID", (), deployer)
        token_address = deploy(
            w3,
            "GeospatialClaimToken",
            ("Palm Oil Geospatial Lot", "CPO-GEO", reg, comp, verifier_address),
            deployer,
        )
        token = contract(w3, "GeospatialClaimToken", token_address)
        send(w3, contract(w3, "Compliance", comp).functions.bindToken(token_address), deployer, expect_success=True)
        reg_contract = contract(w3, "IdentityRegistry", reg)
        send(w3, reg_contract.functions.registerIdentity(deployer, id_a, 360), deployer, expect_success=True)
        investors = [deployer]
        # Anvil dev accounts 1 and 2 are verified holders for the transfer leg. On a public net use
        # the configured investor role addresses.
        for key_name, fallback in (("PRIVATE_KEY_INVESTOR_A", ANVIL_KEY),):
            candidate = os.environ.get(key_name, "")
            if candidate:
                investors.append(Web3().eth.account.from_key(candidate).address)
        if args.network == "anvil":
            investors.append("0x70997970C51812dc3A010C7d01b50e0d17dc79C8")
        for addr in investors[1:]:
            if addr == deployer:
                continue
            try:
                send(w3, reg_contract.functions.registerIdentity(addr, id_b, 360), deployer, expect_success=True)
            except RuntimeError:
                pass
        deployment = {
            "network": args.network,
            "chain_id": chain_id,
            "contracts": {
                "IdentityRegistry": reg,
                "Compliance": comp,
                "OnchainIDInvestorA": id_a,
                "OnchainIDInvestorB": id_b,
                "GeospatialClaimToken": token_address,
            },
            "verifier_address": verifier_address,
            "created_at": datetime.now(timezone.utc).isoformat(),
        }
        (out_dir / "deployment.json").write_text(json.dumps(deployment, indent=2) + "\n", encoding="utf-8")

    token = contract(w3, "GeospatialClaimToken", token_address)
    if args.network != "anvil" and os.environ.get("PRIVATE_KEY_ISSUER"):
        issuer_key = os.environ["PRIVATE_KEY_ISSUER"]
        issuer_addr = Account.from_key(issuer_key).address
        if token.functions.trustedClaimIssuer().call().lower() == issuer_addr.lower():
            verifier_key = issuer_key
            verifier_address = issuer_addr
    domain = make_domain(token, chain_id)
    agent = (
        deployer if args.network == "anvil"
        else Account.from_key(os.environ["PRIVATE_KEY_AGENT"]).address
        if os.environ.get("PRIVATE_KEY_AGENT") else deployer
    )
    holder = (
        deployer if args.network == "anvil"
        else Account.from_key(os.environ["PRIVATE_KEY_INVESTOR_A"]).address
        if os.environ.get("PRIVATE_KEY_INVESTOR_A") else deployer
    )
    recipient = (
        "0x70997970C51812dc3A010C7d01b50e0d17dc79C8" if args.network == "anvil"
        else os.environ.get("TESTNET_INVESTOR_B", deployer)
    )
    if recipient == holder:
        recipient = deployer

    claimed = []
    gates = []
    claims_rows = []
    summary = []
    flagged: dict[str, dict] = {}

    for result in verdicts["results"]:
        plot_id = result["plot_id"]
        verdict = result["verdict"]
        plot_commitment = plots[plot_id]["plot_commitment"]
        ruleset_id = result["ruleset_id"]
        reason = result["reason"]
        policy = claim_policy(result)
        invalid = not policy["sign"]
        log(f"{plot_id}: {verdict} reason={reason[:70]} policy={policy['note']}")

        # Two lots per plot: lot A for the transfer leg, lot B for split then merge.
        lot_ids = []
        for mass in (MASS_A, MASS_B):
            mint_fn = token.functions.mintLot(holder, mass, verdict_hash(verdict))
            lot_id = int(mint_fn.call({"from": agent}))
            tx = send(w3, mint_fn, agent, expect_success=True)
            lot_ids.append(lot_id)
            gates.append({
                "plot_id": plot_id, "verdict": verdict, "operation": "mint", "lot_id": lot_id,
                "gate_outcome": "n/a", "tx_url": explorer_tx_url(args.network, tx["tx_hash"]), **tx,
            })
            send(w3, token.functions.bindPlot(lot_id, plot_commitment), agent, expect_success=True)
            send(w3, token.functions.setClaimRequired(lot_id, True), agent, expect_success=True)

        claim_results = {}
        for lot_id in lot_ids:
            # The gate fix separates the geospatial nonce stream from the generic one.
            nonce = int(token.functions.geospatialClaimNonces(lot_id).call())
            if invalid:
                # Off chain refusal before signing: no signature, no claim tx, no nonce use.
                claim_results[lot_id] = {
                    "signed": False, "tx": None, "nonce": nonce,
                    "note": "rejected before signing: invalid geometry (self_intersection)",
                }
                continue
            valid_until = int(time.time()) + args.ttl_seconds
            claim = build_claim(lot_id, plot_commitment, verdict, ruleset_id, valid_until, nonce)
            signature = sign_claim(verifier_key, domain, claim)
            recovered = recover_claim_signer(domain, claim, signature)
            if recovered.lower() != verifier_address.lower():
                raise RuntimeError("verifier key self-check failed")
            digest = claim_digest(domain, claim["lotId"], claim["plotCommitment"], verdict,
                                  claim["rulesetEpoch"], valid_until, nonce)
            expected_success = policy["expected_claim_status"] == "success"
            tx = send(
                w3,
                token.functions.acceptGeospatialClaim(lot_id, tuple(claim.values()), signature),
                agent,
                expect_success=expected_success,
            )
            claim_results[lot_id] = {"signed": True, "tx": tx, "nonce": nonce, "digest": "0x" + digest.hex()}
            claims_rows.append({
                "plot_id": plot_id, "lot_id": lot_id, "verdict": verdict,
                "reason": reason, "plot_commitment": plot_commitment,
                "ruleset_id": ruleset_id, "ruleset_epoch": claim["rulesetEpoch"],
                "valid_until": valid_until, "nonce": nonce,
                "signed": "yes", "signature": signature, "digest": "0x" + digest.hex(),
                "accept_status": tx["status"], "accept_tx": tx["tx_hash"],
                "accept_tx_url": explorer_tx_url(args.network, tx["tx_hash"]),
                "accept_gas_used": tx["gas_used"], "revert_reason": tx["revert_reason"] or "",
            })

        lot_a, lot_b = lot_ids
        operations = [
            ("transferLot", token.functions.transferLot(recipient, lot_a, TRANSFER_AMOUNT), lot_a),
            ("split", token.functions.split(lot_b, [MASS_B // 2, MASS_B - MASS_B // 2]), lot_b),
            ("retire", token.functions.retire(lot_a, 10), lot_a),
        ]
        opened = True
        child_ids = None
        for name, fn, lot_id in operations:
            if name == "split":
                # Read the child ids before the tx: after splitting, the parent mass is zero.
                try:
                    child_ids = [int(x) for x in fn.call({"from": holder})]
                except Exception:
                    child_ids = None
            tx = send(w3, fn, holder, expect_success=(policy["expected_gate_outcome"] == "opened"))
            if tx["status"] != "success":
                opened = False
            gates.append({
                "plot_id": plot_id, "verdict": verdict, "operation": name, "lot_id": lot_id,
                "gate_outcome": "opened" if tx["status"] == "success" else "blocked",
                "tx_url": explorer_tx_url(args.network, tx["tx_hash"]), **tx,
            })
        # merge the two children of lot B (which inherit the same claim gate).
        split_tx = next(r for r in gates if r["plot_id"] == plot_id and r["operation"] == "split")
        if split_tx["status"] == "success" and child_ids:
            merge_fn = token.functions.merge(child_ids)
        else:
            # No children exist, so merge is attempted on the two minted lots instead.
            merge_fn = token.functions.merge(lot_ids)
        tx = send(w3, merge_fn, holder, expect_success=(policy["expected_gate_outcome"] == "opened"))
        if tx["status"] != "success":
            opened = False
        gates.append({
            "plot_id": plot_id, "verdict": verdict, "operation": "merge", "lot_id": lot_a,
            "gate_outcome": "opened" if tx["status"] == "success" else "blocked",
            "tx_url": explorer_tx_url(args.network, tx["tx_hash"]), **tx,
        })

        claims_ok = all(claim_results[l]["tx"] and claim_results[l]["tx"]["status"] == "success" for l in lot_ids)
        gate_outcome = policy["expected_gate_outcome"] if opened and (claims_ok or invalid) else "blocked"
        if gate_outcome != policy["expected_gate_outcome"]:
            raise RuntimeError(f"unexpected gate outcome for {plot_id}: {gate_outcome}")
        if verdict != "Pass":
            flagged[plot_id] = {"verdict": verdict, "lot_ids": lot_ids, "reason": reason, "invalid": invalid}
        retire_row = next(r for r in gates if r["plot_id"] == plot_id and r["operation"] == "retire")
        frozen = bool(token.functions.isLotFrozen(lot_a).call())
        claimed.append({
            "plot_id": plot_id, "verdict": verdict, "reason": reason,
            "gate_outcome": gate_outcome,
            "invalid_geometry": invalid,
            "claimed_lot_ids": lot_ids,
            "claim_statuses": {str(lot): (claim_results[lot]["tx"]["status"] if claim_results[lot]["tx"] else "not signed") for lot in lot_ids},
            "frozen": frozen,
            "retire_status": retire_row["status"],
            "ruleset_id": ruleset_id,
        })
        summary.append({
            "plot_id": plot_id, "category": result["category"], "verdict": verdict,
            "reason_codes": ",".join(result["reason_codes"]), "reason": reason,
            "invalid_geometry": "yes" if invalid else "no",
            "gate_outcome": gate_outcome,
            "claim_status": "not signed" if invalid else claim_results[lot_a]["tx"]["status"],
            "retire_status": retire_row["status"],
            "frozen": "yes" if frozen else "no",
        })

    # --- Reviewer findings and gate fix behaviour, measured on flagged lots. ---
    findings = []
    if not flagged:
        raise RuntimeError("no flagged lot available for the finding probes")
    generic_plot = next((p for p, v in flagged.items() if v["verdict"] == "Fail"), next(iter(flagged)))
    generic_info = flagged[generic_plot]
    generic_lot = generic_info["lot_ids"][0]
    generic_nonce = int(token.functions.claimNonces(generic_lot).call())
    generic_valid_until = int(time.time()) + args.ttl_seconds
    generic_claim = build_generic_claim(
        generic_lot, text_hash("NON_GEOSPATIAL_GENERIC_CLAIM"), 1, generic_valid_until, generic_nonce
    )
    generic_signature = sign_generic_claim(verifier_key, domain, generic_claim)
    if recover_generic_claim_signer(domain, generic_claim, generic_signature).lower() != verifier_address.lower():
        raise RuntimeError("generic claim verifier key self-check failed")
    generic_digest = generic_claim_digest(domain, generic_claim)
    # Observation only, never asserted. On the merged gate fix both calls are expected to be refused.
    accept_tx = send(
        w3,
        token.functions.acceptSignedClaim(generic_lot, tuple(generic_claim.values()), generic_signature),
        agent,
        expect_success=False,
    )
    transfer_tx = send(
        w3,
        token.functions.transferLot(recipient, generic_lot, 1),
        holder,
        expect_success=False,
    )
    gate_opened = accept_tx["status"] == "success" and transfer_tx["status"] == "success"
    findings.append({
        "probe": "a_non_geospatial_generic_claim",
        "plot_id": generic_plot,
        "verdict": generic_info["verdict"],
        "lot_id": generic_lot,
        "description": "generic ComplianceClaim signed by the same verifier key on a flagged lot",
        "gate_outcome": "opened" if gate_opened else "blocked",
        "status": accept_tx["status"],
        "tx_hash": accept_tx["tx_hash"],
        "gas_used": accept_tx["gas_used"],
        "revert_reason": accept_tx["revert_reason"] or "",
        "transfer_tx": transfer_tx["tx_hash"],
        "transfer_gas_used": transfer_tx["gas_used"],
        "claim_digest": generic_digest,
    })
    gates.append({
        "plot_id": generic_plot, "verdict": generic_info["verdict"],
        "operation": "genericClaimProbe", "lot_id": generic_lot,
        "gate_outcome": "opened" if gate_opened else "blocked",
        "status": accept_tx["status"], "tx_hash": accept_tx["tx_hash"],
        "gas_used": accept_tx["gas_used"], "block_number": accept_tx["block_number"],
        "revert_reason": accept_tx["revert_reason"] or "",
    })
    gates.append({
        "plot_id": generic_plot, "verdict": generic_info["verdict"],
        "operation": "genericClaimProbeTransfer", "lot_id": generic_lot,
        "gate_outcome": "opened" if gate_opened else "blocked",
        "status": transfer_tx["status"], "tx_hash": transfer_tx["tx_hash"],
        "gas_used": transfer_tx["gas_used"], "block_number": transfer_tx["block_number"],
        "revert_reason": transfer_tx["revert_reason"] or "",
    })
    log(f"finding a: generic claim on {generic_plot} ({generic_info['verdict']}) gate="
        f"{'opened' if gate_opened else 'blocked'}")

    retire_plot = next((p for p, v in flagged.items() if p != generic_plot), generic_plot)
    retire_info = flagged[retire_plot]
    retire_lot = retire_info["lot_ids"][0]
    retire_tx = send(
        w3,
        token.functions.retire(retire_lot, 10),
        holder,
        expect_success=False,
    )
    retire_succeeded = retire_tx["status"] == "success"
    findings.append({
        "probe": "b_retire_flagged_lot",
        "plot_id": retire_plot,
        "verdict": retire_info["verdict"],
        "lot_id": retire_lot,
        "description": "retire 10 units from a flagged lot with no accepted geospatial claim",
        "gate_outcome": "opened" if retire_succeeded else "blocked",
        "status": retire_tx["status"],
        "tx_hash": retire_tx["tx_hash"],
        "gas_used": retire_tx["gas_used"],
        "revert_reason": retire_tx["revert_reason"] or "",
        "transfer_tx": "",
        "transfer_gas_used": 0,
        "claim_digest": "",
    })
    gates.append({
        "plot_id": retire_plot, "verdict": retire_info["verdict"],
        "operation": "retireProbe", "lot_id": retire_lot,
        "gate_outcome": "succeeded" if retire_succeeded else "blocked",
        "status": retire_tx["status"], "tx_hash": retire_tx["tx_hash"],
        "gas_used": retire_tx["gas_used"], "block_number": retire_tx["block_number"],
        "revert_reason": retire_tx["revert_reason"] or "",
    })
    log(f"finding b: retire on {retire_plot} ({retire_info['verdict']}) status={retire_tx['status']}")

    fail_plot = next((p for p, v in flagged.items() if v["verdict"] == "Fail" and not v.get("invalid")), None)
    if fail_plot is None:
        log("finding c and d: skipped (no signed Fail verdict among the 6 plots under EUDR)")
        for probe, description in (
            ("c_fail_freezes_lot", "Fail verdict freezes the lot"),
            ("d_fail_blocks_flag_clearing", "agent cannot clear the flag on a Fail lot"),
        ):
            findings.append({
                "probe": probe,
                "plot_id": "none",
                "verdict": "n/a",
                "lot_id": "",
                "description": description,
                "gate_outcome": "not_triggered",
                "status": "not_triggered",
                "tx_hash": "",
                "gas_used": 0,
                "revert_reason": "",
                "transfer_tx": "",
                "transfer_gas_used": 0,
                "claim_digest": "",
                "frozen": "n/a",
            })
    else:
        fail_lot = flagged[fail_plot]["lot_ids"][0]
        frozen = bool(token.functions.isLotFrozen(fail_lot).call())
        unfreeze_tx = send(w3, token.functions.unfreeze(fail_lot), deployer, expect_success=False)
        clear_tx = send(w3, token.functions.setClaimRequired(fail_lot, False), deployer, expect_success=False)
        for probe, description, tx in (
            ("c_fail_freezes_lot", "Fail verdict freezes the lot", unfreeze_tx),
            ("d_fail_blocks_flag_clearing", "agent cannot clear the flag on a Fail lot", clear_tx),
        ):
            outcome = "opened" if tx["status"] == "success" else "blocked"
            findings.append({
                "probe": probe,
                "plot_id": fail_plot,
                "verdict": "Fail",
                "lot_id": fail_lot,
                "description": description,
                "gate_outcome": outcome,
                "status": tx["status"],
                "tx_hash": tx["tx_hash"],
                "gas_used": tx["gas_used"],
                "revert_reason": tx["revert_reason"] or "",
                "transfer_tx": "",
                "transfer_gas_used": 0,
                "claim_digest": "",
                "frozen": "yes" if frozen else "no",
            })
            gates.append({
                "plot_id": fail_plot, "verdict": "Fail",
                "operation": "unfreezeProbe" if probe.startswith("c_") else "clearFlagProbe",
                "lot_id": fail_lot,
                "gate_outcome": outcome,
                "status": tx["status"], "tx_hash": tx["tx_hash"],
                "gas_used": tx["gas_used"], "block_number": tx["block_number"],
                "revert_reason": tx["revert_reason"] or "",
            })
        log(f"finding c and d: Fail lot frozen={frozen}, unfreeze={unfreeze_tx['status']}, "
            f"clear flag={clear_tx['status']}")

    verdict_rows = [{
        "plot_id": r["plot_id"], "category": r["category"], "verdict": r["verdict"],
        "status": r["status"], "reason_codes": ",".join(r["reason_codes"]),
        "reason": r["reason"], "invalid_geometry": "yes" if r["invalid_geometry"] else "no",
        "ruleset_id": r["ruleset_id"], "dataset_epoch": r["dataset_epoch"],
    } for r in verdicts["results"]]
    write_csv(out_dir / "verdicts.csv",
              ["plot_id", "category", "verdict", "status", "reason_codes", "reason",
               "invalid_geometry", "ruleset_id", "dataset_epoch"], verdict_rows)
    write_csv(out_dir / "claims.csv",
              ["plot_id", "lot_id", "verdict", "reason", "plot_commitment", "ruleset_id",
               "ruleset_epoch", "valid_until", "nonce", "signed", "digest", "accept_status",
               "accept_tx", "accept_tx_url", "accept_gas_used", "revert_reason"], claims_rows)
    write_csv(out_dir / "gates.csv",
              ["plot_id", "verdict", "operation", "lot_id", "gate_outcome", "status",
               "tx_hash", "tx_url", "gas_used", "block_number", "revert_reason"], gates)
    write_csv(out_dir / "summary.csv",
              ["plot_id", "category", "verdict", "reason_codes", "reason", "invalid_geometry",
               "claim_status", "retire_status", "frozen", "gate_outcome"], summary)
    write_csv(out_dir / "findings.csv",
              ["probe", "plot_id", "verdict", "lot_id", "description", "gate_outcome", "status",
               "tx_hash", "gas_used", "revert_reason", "transfer_tx", "transfer_gas_used",
               "claim_digest", "frozen"], findings)
    (out_dir / "run.json").write_text(json.dumps({
        "network": args.network, "chain_id": chain_id, "rpc": rpc,
        "token": token_address, "domain": domain,
        "dataset_epoch": verdicts["dataset_epoch"], "ruleset_id": verdicts["ruleset_id"],
        "results": claimed, "findings": findings,
    }, indent=2) + "\n", encoding="utf-8")
    for row in summary:
        log(f"{row['plot_id']}: {row['verdict']} gate={row['gate_outcome']} claim={row['claim_status']}")
    log(f"wrote {out_dir}/*.csv")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
