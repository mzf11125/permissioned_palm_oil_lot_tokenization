#!/usr/bin/env python3
"""Render an entity relationship diagram for the Solidity lot and claim data model.

Dataclass fields mirror LotMetadata and ComplianceClaim in src/common/LotTokenBase.sol,
GeospatialClaim and lotPlotCommitment in src/standards/erc3643/GeospatialClaimToken.sol,
and the per lot ledger in ERC3643LotToken. Bytes32 values are represented as hex strings.
Typed references exist only to show relationships in the diagram. Solidity stores ids or
commitments, not Python object references.

Run with the diagram venv:
  PATH=/home/linuxbrew/.linuxbrew/bin:$PATH /tmp/opencode/diagram-venv/bin/python \
    paper/figures/data_model.py
Cairosvg is provided by /usr/bin/python3 and is called as a subprocess.
"""

from __future__ import annotations

import os
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

os.environ["PATH"] = "/home/linuxbrew/.linuxbrew/bin:" + os.environ.get("PATH", "")

import erdantic as er  # noqa: E402

HERE = Path(__file__).resolve().parent
SVG = HERE / "fig-data-model.svg"
PDF = HERE / "fig-data-model.pdf"


@dataclass
class PlotCommitment:
    """One real corpus plot and the commitment derived by script/geospatial_commit.py."""

    plot_id: str
    category: str
    scaled_coordinates: tuple[int, ...]
    commitment: str


@dataclass
class Lot:
    """LotMetadata in LotTokenBase. mass is integer kilograms and createdAt is a timestamp."""

    lot_id: int
    mass: int
    origin_hash: str
    is_frozen: bool
    created_at: int
    compliance_claim_hash: str
    claim_expiry: int
    claim_required: bool


@dataclass
class ComplianceClaim:
    """EIP-712 ComplianceClaim. claimType and the digest are bytes32 in Solidity."""

    lot: Lot
    claim_type: str
    value: int
    valid_until: int
    nonce: int


@dataclass
class GeospatialClaim:
    """EIP-712 GeospatialClaim. The plot field represents the bytes32 plotCommitment."""

    lot: Lot
    plot_commitment: PlotCommitment
    verdict: str
    ruleset_epoch: str
    valid_until: int
    nonce: int


@dataclass
class ClaimGate:
    """Logical view of the inherited gate. It reads the claim fields on Lot and claimNonces."""

    lot: Lot
    claim_nonces: int


@dataclass
class TokenBalance:
    """Per lot balance entry in the ERC-3643 style ledger. holder is an address."""

    lot: Lot
    holder: str
    balance: int


MODELS = [Lot, ComplianceClaim, GeospatialClaim, PlotCommitment, ClaimGate, TokenBalance]


def main() -> None:
    diagram = er.create(*MODELS)
    if len(diagram.models) != len(MODELS):
        raise RuntimeError("erdantic did not discover every data model")

    er.draw(
        *MODELS,
        out=str(SVG),
        terminal_models=[PlotCommitment, ComplianceClaim, GeospatialClaim, ClaimGate, TokenBalance],
        graph_attr={
            "rankdir": "LR",
            "nodesep": "0.02",
            "ranksep": "0.05",
            "margin": "0.01",
        },
        node_attr={
            "fontname": "Helvetica",
            "fontsize": "8",
            "fontcolor": "black",
            "color": "black",
            "fillcolor": "white",
        },
        edge_attr={
            "fontname": "Helvetica",
            "fontsize": "8",
            "fontcolor": "gray25",
            "color": "gray25",
        },
    )

    converter = (
        "import cairosvg,sys;"
        "cairosvg.svg2pdf(url=sys.argv[1],write_to=sys.argv[2])"
    )
    subprocess.run(
        ["/usr/bin/python3", "-c", converter, str(SVG), str(PDF)],
        check=True,
    )
    print("wrote", SVG)
    print("wrote", PDF)


if __name__ == "__main__":
    main()
