#!/usr/bin/env python3
"""Unit tests for the signed geospatial claim builder and the expected gate outcomes.

Run with:
  PYTHONPATH=script /tmp/opencode/palmgeo2e-venv/bin/python -m unittest test.geospatial_claims_test -v
"""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "script"))

from eth_account import Account  # noqa: E402
from eth_account.messages import encode_typed_data  # noqa: E402

from geospatial_claims import (  # noqa: E402
    CLAIM_TYPES,
    build_claim,
    build_generic_claim,
    claim_digest,
    claim_policy,
    domain_separator,
    generic_claim_digest,
    recover_generic_claim_signer,
    sign_generic_claim,
    hex32,
    keccak256,
    normalize_hex32,
    recover_claim_signer,
    sign_claim,
    text_hash,
    verdict_hash,
)

KEY = "0x" + "11" * 32
SIGNER = Account.from_key(KEY).address
DOMAIN = {
    "name": "Palm Oil Geospatial Lot",
    "version": "1",
    "chainId": 31337,
    "verifyingContract": "0xCf7Ed3AccA5a467e9e704C703E8D87F634fB0Fc9",
}
COMMITMENT = "0xb7832b358af64c7a44e29a789581e8fa7fcab0705727058ebe83386070fec7d2"
RULESET_ID = "EUDR-ID-HONESTY-1.0.0+YIELD:0xa57f+FOREST:0x05ce+LOSS:0xb82a"


class ClaimBuilderTest(unittest.TestCase):
    def test_verdict_bytes_match_contract(self):
        self.assertEqual(verdict_hash("Pass"), text_hash("Pass"))
        self.assertEqual(verdict_hash("Fail"), hex32(keccak256(b"Fail")))
        self.assertNotEqual(verdict_hash("Pass"), verdict_hash("Fail"))
        with self.assertRaises(ValueError):
            verdict_hash("Review ")

    def test_claim_fields(self):
        c = build_claim(7, COMMITMENT, "Pass", RULESET_ID, 1_900_000_000, 3)
        self.assertEqual(c["lotId"], 7)
        self.assertEqual(c["plotCommitment"], normalize_hex32(COMMITMENT))
        self.assertEqual(c["verdict"], verdict_hash("Pass"))
        self.assertEqual(c["rulesetEpoch"], text_hash(RULESET_ID))
        self.assertEqual(c["validUntil"], 1_900_000_000)
        self.assertEqual(c["nonce"], 3)

    def test_digest_matches_eth_account_typed_data(self):
        c = build_claim(7, COMMITMENT, "Pass", RULESET_ID, 1_900_000_000, 3)
        signable = encode_typed_data(
            domain_data=DOMAIN,
            message_types={"GeospatialClaim": CLAIM_TYPES["GeospatialClaim"]},
            message_data=c,
        )
        expected = keccak256(b"\x19\x01" + signable.header + signable.body)
        actual = claim_digest(DOMAIN, 7, COMMITMENT, "Pass", c["rulesetEpoch"], 1_900_000_000, 3)
        self.assertEqual(actual, expected)

    def test_domain_separator_uses_token_domain(self):
        signable = encode_typed_data(
            domain_data=DOMAIN,
            message_types={"GeospatialClaim": CLAIM_TYPES["GeospatialClaim"]},
            message_data=build_claim(1, COMMITMENT, "Pass", RULESET_ID, 1_900_000_000, 0),
        )
        self.assertEqual(domain_separator("Palm Oil Geospatial Lot", "1", 31337, DOMAIN["verifyingContract"]),
                         signable.header)

    def test_signature_recovers_to_verifier(self):
        c = build_claim(7, COMMITMENT, "Pass", RULESET_ID, 1_900_000_000, 3)
        signature = sign_claim(KEY, DOMAIN, c)
        self.assertEqual(recover_claim_signer(DOMAIN, c, signature).lower(), SIGNER.lower())

    def test_every_signed_field_binds_the_digest(self):
        base = build_claim(7, COMMITMENT, "Pass", RULESET_ID, 1_900_000_000, 3)
        digest = lambda c: claim_digest(
            DOMAIN, c["lotId"], c["plotCommitment"], "Pass", c["rulesetEpoch"], c["validUntil"], c["nonce"]
        )
        variants = [
            {**base, "lotId": 8},
            {**base, "plotCommitment": "0x" + "cd" * 32},
            {**base, "rulesetEpoch": text_hash("a different ruleset")},
            {**base, "validUntil": 1_900_000_001},
            {**base, "nonce": 4},  # the one time counter
        ]
        self.assertEqual(len({digest(c) for c in [base, *variants]}), 6)

    def test_verdict_field_binds_the_digest(self):
        d_pass = claim_digest(DOMAIN, 7, COMMITMENT, "Pass", text_hash(RULESET_ID), 1_900_000_000, 3)
        d_fail = claim_digest(DOMAIN, 7, COMMITMENT, "Fail", text_hash(RULESET_ID), 1_900_000_000, 3)
        self.assertNotEqual(d_pass, d_fail)


class GenericClaimFindingTest(unittest.TestCase):
    def test_generic_claim_signed_by_same_key(self):
        claim = build_generic_claim(3, text_hash("NON_GEOSPATIAL_GENERIC_CLAIM"), 1, 1_900_000_000, 0)
        signature = sign_generic_claim(KEY, DOMAIN, claim)
        self.assertEqual(recover_generic_claim_signer(DOMAIN, claim, signature).lower(), SIGNER.lower())

    def test_generic_and_geospatial_claims_have_distinct_digests(self):
        geo = build_claim(3, COMMITMENT, "Fail", RULESET_ID, 1_900_000_000, 0)
        generic = build_generic_claim(3, text_hash("NON_GEOSPATIAL_GENERIC_CLAIM"), 1, 1_900_000_000, 0)
        self.assertNotEqual(
            "0x" + claim_digest(DOMAIN, 3, COMMITMENT, "Fail", geo["rulesetEpoch"], 1_900_000_000, 0).hex(),
            generic_claim_digest(DOMAIN, generic),
        )


class ExpectedOutcomeTest(unittest.TestCase):
    def test_pass_opens_gate(self):
        result = {"verdict": "Pass", "invalid_geometry": False}
        self.assertEqual(claim_policy(result)["expected_claim_status"], "success")
        self.assertEqual(claim_policy(result)["expected_gate_outcome"], "opened")

    def test_non_pass_stays_blocked(self):
        review = claim_policy({"verdict": "Review", "invalid_geometry": False})
        self.assertTrue(review["sign"])
        self.assertEqual(review["expected_claim_status"], "reverted")
        self.assertEqual(review["expected_gate_outcome"], "blocked")
        self.assertFalse(review["expected_frozen"])

        fail = claim_policy({"verdict": "Fail", "invalid_geometry": False})
        self.assertTrue(fail["sign"])
        self.assertEqual(fail["expected_claim_status"], "success")
        self.assertEqual(fail["expected_gate_outcome"], "blocked")
        self.assertTrue(fail["expected_frozen"])
        self.assertTrue(fail["expected_flag_clear_blocked"])

    def test_invalid_geometry_refused_before_signing(self):
        policy = claim_policy({"verdict": "Fail", "invalid_geometry": True})
        self.assertFalse(policy["sign"])
        self.assertEqual(policy["expected_claim_status"], "not signed")
        self.assertEqual(policy["expected_gate_outcome"], "blocked")


if __name__ == "__main__":
    unittest.main()
