#!/usr/bin/env python3
"""Build the EIP-712 GeospatialClaim that GeospatialClaimToken verifies.

The token struct, typehash and domain are defined in src/standards/erc3643/GeospatialClaimToken.sol
and LotTokenBase.sol. Everything here is derived from those definitions. The rulesetEpoch is
keccak256 of the ruleset id the companion Paper B verifier signed under. The verdict is keccak256
of the GIS verdict string ("Pass", "Review", "Fail"). The nonce is the per-lot one time counter
read from claimNonces(lotId) on chain.

No private key is printed, logged or written anywhere except the two secret env files named in the
task. Signing is done with eth_account; eth_account is only imported when sign_claim is called so
that reading commitments and hashing works in a bare python3 environment too.
"""

from __future__ import annotations

import os
from pathlib import Path

from Crypto.Hash import keccak

ROOT = Path(__file__).resolve().parent.parent
SECRET_FILE = Path.home() / ".config/tawf-secrets/palm-oil-testnet.env"
ENV_FILE = ROOT / ".env"
VERIFIER_KEY_NAME = "GEOSPATIAL_VERIFIER_PRIVATE_KEY"

GEOSPATIAL_CLAIM_TYPE = (
    "GeospatialClaim(uint256 lotId,bytes32 plotCommitment,bytes32 verdict,"
    "bytes32 rulesetEpoch,uint256 validUntil,uint256 nonce)"
)
# The inherited generic claim path, measured as a finding. It is signed by the same trusted key.
GENERIC_CLAIM_TYPE = (
    "ComplianceClaim(uint256 lotId,bytes32 claimType,uint256 value,uint256 validUntil,uint256 nonce)"
)
EIP712_DOMAIN_TYPE = (
    "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
)

# eth_account / encode_typed_data message_types format. The domain uses the four standard
# fields; the token's EIP712Domain() has no salt and no extensions.
CLAIM_TYPES = {
    "EIP712Domain": [
        {"name": "name", "type": "string"},
        {"name": "version", "type": "string"},
        {"name": "chainId", "type": "uint256"},
        {"name": "verifyingContract", "type": "address"},
    ],
    "GeospatialClaim": [
        {"name": "lotId", "type": "uint256"},
        {"name": "plotCommitment", "type": "bytes32"},
        {"name": "verdict", "type": "bytes32"},
        {"name": "rulesetEpoch", "type": "bytes32"},
        {"name": "validUntil", "type": "uint256"},
        {"name": "nonce", "type": "uint256"},
    ],
}

GENERIC_CLAIM_TYPES = {
    "EIP712Domain": CLAIM_TYPES["EIP712Domain"],
    "ComplianceClaim": [
        {"name": "lotId", "type": "uint256"},
        {"name": "claimType", "type": "bytes32"},
        {"name": "value", "type": "uint256"},
        {"name": "validUntil", "type": "uint256"},
        {"name": "nonce", "type": "uint256"},
    ],
}


def keccak256(data: bytes) -> bytes:
    digest = keccak.new(digest_bits=256)
    digest.update(data)
    return digest.digest()


def hex32(data: bytes) -> str:
    return "0x" + data.hex()


def text_hash(text: str) -> str:
    """keccak256 of UTF-8 text, returned as a 0x-prefixed bytes32."""
    return hex32(keccak256(text.encode("utf-8")))


def verdict_hash(verdict: str) -> str:
    """The bytes32 the contract compares against VERDICT_PASS = keccak256('Pass')."""
    if verdict not in ("Pass", "Review", "Fail"):
        raise ValueError(f"unsupported verdict: {verdict}")
    return text_hash(verdict)


def claim_policy(result: dict) -> dict:
    """Decide the signed-claim action and the expected gate outcome for one verifier result.

    Invalid geometry is refused before any signature is made. Every other verifier result is
    signed with its actual verdict: the token accepts Pass and rejects Review and Fail with
    VerdictNotPass, so their gates stay blocked.
    """
    verdict = result["verdict"]
    if verdict not in ("Pass", "Review", "Fail"):
        raise ValueError(f"unsupported verdict: {verdict}")
    invalid = bool(result.get("invalid_geometry"))
    if invalid:
        claim_status = "not signed"
        gate = "blocked"
        note = "rejected before signing: invalid geometry"
    elif verdict == "Pass":
        claim_status = "success"
        gate = "opened"
        note = "Pass opens the claim gate"
    elif verdict == "Fail":
        claim_status = "success"
        gate = "blocked"
        note = "Fail is recorded, freezes the lot and keeps the gate closed"
    else:
        claim_status = "reverted"
        gate = "blocked"
        note = "Review is rejected by VerdictNotPass"
    return {
        "sign": not invalid,
        "verdict": verdict,
        "expected_claim_status": claim_status,
        "expected_gate_outcome": gate,
        "expected_frozen": verdict == "Fail" and not invalid,
        "expected_flag_clear_blocked": verdict == "Fail" and not invalid,
        "note": note,
    }


def claim_struct_hash(
    lot_id: int,
    plot_commitment: str,
    verdict: str,
    ruleset_epoch: str,
    valid_until: int,
    nonce: int,
) -> bytes:
    # abi.encode of (typehash, uint256, bytes32, bytes32, bytes32, uint256, uint256)
    words = [
        keccak256(GEOSPATIAL_CLAIM_TYPE.encode("ascii")),
        lot_id.to_bytes(32, "big"),
        bytes.fromhex(remove_0x(plot_commitment)),
        bytes.fromhex(remove_0x(verdict_hash(verdict))),
        bytes.fromhex(remove_0x(ruleset_epoch)),
        valid_until.to_bytes(32, "big"),
        nonce.to_bytes(32, "big"),
    ]
    return keccak256(b"".join(words))


def domain_separator(name: str, version: str, chain_id: int, verifying_contract: str) -> bytes:
    from eth_utils import to_checksum_address

    words = [
        keccak256(EIP712_DOMAIN_TYPE.encode("ascii")),
        keccak256(name.encode("utf-8")),
        keccak256(version.encode("utf-8")),
        chain_id.to_bytes(32, "big"),
        int(to_checksum_address(verifying_contract), 16).to_bytes(20, "big").rjust(32, b"\x00"),
    ]
    return keccak256(b"".join(words))


def claim_digest(
    domain: dict,
    lot_id: int,
    plot_commitment: str,
    verdict: str,
    ruleset_epoch: str,
    valid_until: int,
    nonce: int,
) -> bytes:
    ds = domain_separator(
        domain["name"], domain["version"], int(domain["chainId"]), domain["verifyingContract"]
    )
    sh = claim_struct_hash(lot_id, plot_commitment, verdict, ruleset_epoch, valid_until, nonce)
    return keccak256(b"\x19\x01" + ds + sh)


def make_domain(token_contract, chain_id: int, name: str | None = None, version: str | None = None) -> dict:
    """Prefer the domain the contract actually reports over hard coded values."""
    from eth_utils import to_checksum_address

    fields, reported_name, reported_version, reported_chain, verifying, _salt, _ext = (
        token_contract.functions.eip712Domain().call()
    )
    return {
        "name": name if name is not None else (reported_name or "Palm Oil Geospatial Lot"),
        "version": version if version is not None else (reported_version or "1"),
        "chainId": int(chain_id if reported_chain == 0 else reported_chain),
        "verifyingContract": to_checksum_address(verifying),
    }


def build_claim(
    lot_id: int,
    plot_commitment: str,
    verdict: str,
    ruleset_id: str,
    valid_until: int,
    nonce: int,
) -> dict:
    """Build the claim dict accepted by GeospatialClaimToken.acceptGeospatialClaim."""
    if not isinstance(valid_until, int) or valid_until <= 0:
        raise ValueError("validUntil must be a positive unix timestamp")
    if not isinstance(nonce, int) or nonce < 0:
        raise ValueError("nonce must be a non-negative integer")
    if len(remove_0x(plot_commitment)) != 64:
        raise ValueError("plotCommitment must be bytes32")
    return {
        "lotId": lot_id,
        "plotCommitment": normalize_hex32(plot_commitment),
        "verdict": verdict_hash(verdict),
        "rulesetEpoch": text_hash(ruleset_id),
        "validUntil": valid_until,
        "nonce": nonce,
    }


def normalize_hex32(value: str) -> str:
    return "0x" + remove_0x(value).lower()


def remove_0x(value: str) -> str:
    value = str(value)
    return value[2:] if value.startswith("0x") else value


def sign_claim(private_key: str, domain: dict, claim: dict) -> str:
    """EIP-712 (eth_signTypedData_v4) signature over GeospatialClaim. Never logs the key."""
    from eth_account import Account
    from eth_account.messages import encode_typed_data

    signable = encode_typed_data(
        domain_data={
            "name": domain["name"],
            "version": domain["version"],
            "chainId": int(domain["chainId"]),
            "verifyingContract": domain["verifyingContract"],
        },
        message_types={"GeospatialClaim": CLAIM_TYPES["GeospatialClaim"]},
        message_data=claim,
    )
    signed = Account.sign_message(signable, private_key=private_key)
    return "0x" + signed.signature.hex()


def build_generic_claim(
    lot_id: int, claim_type: str, value: int, valid_until: int, nonce: int
) -> dict:
    """Build the inherited ComplianceClaim (not a geospatial verdict) for the finding probe."""
    return {
        "lotId": lot_id,
        "claimType": normalize_hex32(claim_type),
        "value": value,
        "validUntil": valid_until,
        "nonce": nonce,
    }


def sign_generic_claim(private_key: str, domain: dict, claim: dict) -> str:
    """EIP-712 signature over the inherited generic ComplianceClaim. Never logs the key."""
    from eth_account import Account
    from eth_account.messages import encode_typed_data

    signable = encode_typed_data(
        domain_data={
            "name": domain["name"],
            "version": domain["version"],
            "chainId": int(domain["chainId"]),
            "verifyingContract": domain["verifyingContract"],
        },
        message_types={"ComplianceClaim": GENERIC_CLAIM_TYPES["ComplianceClaim"]},
        message_data=claim,
    )
    signed = Account.sign_message(signable, private_key=private_key)
    return "0x" + signed.signature.hex()


def generic_claim_digest(domain: dict, claim: dict) -> str:
    from eth_account.messages import encode_typed_data

    signable = encode_typed_data(
        domain_data=domain,
        message_types={"ComplianceClaim": GENERIC_CLAIM_TYPES["ComplianceClaim"]},
        message_data=claim,
    )
    return "0x" + keccak256(b"\x19\x01" + signable.header + signable.body).hex()


def recover_claim_signer(domain: dict, claim: dict, signature: str) -> str:
    """Verification helper used by the tests."""
    from eth_account import Account
    from eth_account.messages import encode_typed_data

    signable = encode_typed_data(
        domain_data=domain,
        message_types={"GeospatialClaim": CLAIM_TYPES["GeospatialClaim"]},
        message_data=claim,
    )
    return Account.recover_message(signable, signature=bytes.fromhex(remove_0x(signature)))


def recover_generic_claim_signer(domain: dict, claim: dict, signature: str) -> str:
    from eth_account import Account
    from eth_account.messages import encode_typed_data

    signable = encode_typed_data(
        domain_data=domain,
        message_types={"ComplianceClaim": GENERIC_CLAIM_TYPES["ComplianceClaim"]},
        message_data=claim,
    )
    return Account.recover_message(signable, signature=bytes.fromhex(remove_0x(signature)))


def read_env_file(path: Path) -> dict:
    values: dict[str, str] = {}
    if not path.exists():
        return values
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key.strip()] = value.strip()
    return values


def load_verifier_key(*, create_if_missing: bool = True) -> str:
    """Read the fresh testnet verifier key from the two allowed locations only.

    Writes a newly generated key to both locations when absent. The key is never printed, never
    included in an exception message, and never stored in the repository except the ignored .env.
    """
    from eth_account import Account

    secret_values = read_env_file(SECRET_FILE)
    env_values = read_env_file(ENV_FILE)
    key = os.environ.get(VERIFIER_KEY_NAME) or secret_values.get(VERIFIER_KEY_NAME) or env_values.get(VERIFIER_KEY_NAME)
    if key:
        if not key.startswith("0x") or len(key) != 66:
            raise ValueError("GEOSPATIAL_VERIFIER_PRIVATE_KEY is malformed")
        # Keep the two stores in sync without changing the key.
        _upsert_env(SECRET_FILE, VERIFIER_KEY_NAME, key)
        _upsert_env(ENV_FILE, VERIFIER_KEY_NAME, key)
        return key
    if not create_if_missing:
        raise RuntimeError("no verifier key configured")
    key = Account.create().key.hex()
    if not key.startswith("0x"):
        key = "0x" + key
    _upsert_env(SECRET_FILE, VERIFIER_KEY_NAME, key)
    _upsert_env(ENV_FILE, VERIFIER_KEY_NAME, key)
    return key


def _upsert_env(path: Path, key: str, value: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    lines = path.read_text(encoding="utf-8").splitlines() if path.exists() else []
    replaced = False
    for i, line in enumerate(lines):
        if line.strip().startswith(f"{key}="):
            lines[i] = f"{key}={value}"
            replaced = True
            break
    if not replaced:
        if lines and lines[-1].strip():
            lines.append("")
        lines.append(f"# Fresh testnet verifier key for signed geospatial claims. Never commit or print.")
        lines.append(f"{key}={value}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    try:
        path.chmod(0o600)
    except OSError:
        pass
