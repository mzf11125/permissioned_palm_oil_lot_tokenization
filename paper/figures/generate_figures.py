#!/usr/bin/env python3
"""
Generate vector figures for Paper A:
- fig-lifecycle.svg & fig-lifecycle.pdf
- fig-standards.svg & fig-standards.pdf
- fig-harness.svg & fig-harness.pdf
And corresponding .excalidraw JSON files.
"""

import os
import subprocess
import json

OUT_DIR = "/home/zidan/Documents/Github/erc-lot-benchmark/paper/figures"
os.makedirs(OUT_DIR, exist_ok=True)

# ----------------------------------------------------------------------
# 1. FIG-LIFECYCLE (Single Column: 252 x 310)
# ----------------------------------------------------------------------
svg_lifecycle = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 252 320" width="252" height="320">
  <defs>
    <marker id="arr" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1 L 10 5 L 0 9 z" fill="#000000"/>
    </marker>
    <marker id="arr-gray" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1 L 10 5 L 0 9 z" fill="#4f4f4f"/>
    </marker>
  </defs>

  <!-- Background -->
  <rect width="252" height="320" fill="#ffffff"/>

  <!-- Physical Intake Source -->
  <rect x="10" y="8" width="232" height="26" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.1"/>
  <text x="126" y="21" font-family="Helvetica, Arial, sans-serif" font-size="8" font-weight="bold" text-anchor="middle" fill="#000000">Physical Origin: Plantation Harvest &amp; Mill Extraction</text>
  <text x="126" y="30" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-style="italic" text-anchor="middle" fill="#4f4f4f">Fresh Fruit Bunches (FFB) to Crude Palm Oil (CPO)</text>

  <!-- Arrow: Mint -->
  <line x1="126" y1="34" x2="126" y2="50" stroke="#000000" stroke-width="1.1" marker-end="url(#arr)"/>
  <text x="132" y="44" font-family="Courier, monospace" font-size="6.5" font-weight="bold" fill="#000000">mintLot(to, qty, H_origin)</text>

  <!-- State: ACTIVE LOT (Central Box) -->
  <rect x="26" y="52" width="200" height="72" rx="4" fill="#fafafa" stroke="#000000" stroke-width="1.3"/>
  <rect x="26" y="52" width="200" height="18" rx="4" fill="#e1e1e1" stroke="#000000" stroke-width="1.3"/>
  <text x="126" y="64" font-family="Helvetica, Arial, sans-serif" font-size="8.5" font-weight="bold" text-anchor="middle" fill="#000000">STATE: ACTIVE LOT</text>
  <text x="34" y="81" font-family="Helvetica, Arial, sans-serif" font-size="7" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">lotId</tspan>: Unique lot / partition identifier</text>
  <text x="34" y="93" font-family="Helvetica, Arial, sans-serif" font-size="7" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">quantity</tspan>: Divisible physical mass (kg / tonnes)</text>
  <text x="34" y="105" font-family="Helvetica, Arial, sans-serif" font-size="7" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">custodian</tspan>: Current verified holder address</text>
  <text x="34" y="117" font-family="Helvetica, Arial, sans-serif" font-size="7" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">metaHash</tspan>: Immutable parcel &amp; ticket digest</text>

  <!-- Transformations: Split & Merge (Left and Right branches) -->
  <!-- Split loop -->
  <path d="M 36 124 L 36 142 L 55 142 L 55 130" fill="none" stroke="#000000" stroke-width="1" marker-end="url(#arr)"/>
  <text x="12" y="152" font-family="Courier, monospace" font-size="6.5" font-weight="bold" fill="#000000">splitLot()</text>
  <text x="12" y="161" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#4f4f4f">1 lot to N daughters</text>

  <!-- Merge loop -->
  <path d="M 216 124 L 216 142 L 197 142 L 197 130" fill="none" stroke="#000000" stroke-width="1" marker-end="url(#arr)"/>
  <text x="240" y="152" font-family="Courier, monospace" font-size="6.5" font-weight="bold" text-anchor="end" fill="#000000">mergeLots()</text>
  <text x="240" y="161" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="end" fill="#4f4f4f">M lots to 1 blend</text>

  <!-- Transfer with Claim (Center downward) -->
  <line x1="126" y1="124" x2="126" y2="162" stroke="#000000" stroke-width="1.1" marker-end="url(#arr)"/>
  <text x="130" y="140" font-family="Courier, monospace" font-size="6.5" font-weight="bold" fill="#000000">transferLotWithClaim()</text>
  <text x="130" y="150" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#4f4f4f">requires signed attestation</text>

  <!-- State: SUSPENDED LOT (Right box) -->
  <rect x="146" y="168" width="96" height="42" rx="3" fill="#f9f9f9" stroke="#4f4f4f" stroke-dasharray="3,2" stroke-width="1"/>
  <text x="194" y="180" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">SUSPENDED LOT</text>
  <text x="194" y="191" font-family="Helvetica, Arial, sans-serif" font-size="6.5" text-anchor="middle" fill="#4f4f4f">Administrative freeze</text>
  <text x="194" y="202" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="middle" fill="#000000">All transfers blocked</text>

  <!-- Freeze & Unfreeze lines -->
  <line x1="100" y1="180" x2="142" y2="180" stroke="#000000" stroke-width="1" marker-end="url(#arr)"/>
  <text x="121" y="177" font-family="Courier, monospace" font-size="6" text-anchor="middle" fill="#000000">freezeLot(true)</text>
  <line x1="142" y1="195" x2="100" y2="195" stroke="#4f4f4f" stroke-dasharray="2,2" stroke-width="1" marker-end="url(#arr-gray)"/>
  <text x="121" y="204" font-family="Courier, monospace" font-size="6" text-anchor="middle" fill="#4f4f4f">unfreeze</text>

  <!-- State: RETIRED (Terminal Burn) -->
  <rect x="10" y="168" width="86" height="42" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.1"/>
  <text x="53" y="181" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">RETIRED LOT</text>
  <text x="53" y="192" font-family="Helvetica, Arial, sans-serif" font-size="6.5" text-anchor="middle" fill="#4f4f4f">Terminal Burn</text>
  <text x="53" y="202" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="middle" fill="#242424">Refined / Exported</text>

  <line x1="53" y1="124" x2="53" y2="164" stroke="#000000" stroke-width="1" marker-end="url(#arr)"/>
  <text x="49" y="138" font-family="Courier, monospace" font-size="6" text-anchor="end" fill="#000000">retireLot()</text>

  <!-- Mass Balance Invariant Rule Box -->
  <rect x="10" y="218" width="232" height="46" rx="3" fill="#ffffff" stroke="#000000" stroke-width="1.2"/>
  <rect x="10" y="218" width="232" height="15" rx="3" fill="#393939" stroke="#000000" stroke-width="1.2"/>
  <text x="126" y="229" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#ffffff">MASS BALANCE CONSERVATION INVARIANT</text>
  <text x="126" y="244" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">&#8721; Q_out &#8804; &#8721; Q_in &#215; (1 - &#955;)   |   Exact: &#8721; Q_out = &#8721; Q_in (&#955; = 0)</text>
  <text x="126" y="256" font-family="Helvetica, Arial, sans-serif" font-size="6.5" text-anchor="middle" fill="#4f4f4f">Atomic reversion on volume inflation across split, merge, and mint operations</text>

  <!-- Compliance Attestation Box -->
  <rect x="10" y="270" width="232" height="42" rx="3" fill="#f9f9f9" stroke="#737373" stroke-width="0.9"/>
  <text x="16" y="282" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" fill="#000000">Signed External Compliance Claim Structure</text>
  <text x="16" y="294" font-family="Courier, monospace" font-size="6.5" fill="#242424">C = &lt;lotId, subject, claimTopic, validUntil, H_data, &#963;&gt;</text>
  <text x="16" y="305" font-family="Helvetica, Arial, sans-serif" font-size="6.5" fill="#4f4f4f">Token validates ECDSA signature off-chain certifier. No on-chain GIS / satellite logic.</text>
</svg>
"""

# ----------------------------------------------------------------------
# 2. FIG-STANDARDS (Double Column: 504 x 205)
# ----------------------------------------------------------------------
svg_standards = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 504 205" width="504" height="205">
  <!-- Background -->
  <rect width="504" height="205" fill="#ffffff"/>

  <!-- Top Title / Scope Bar -->
  <rect x="10" y="8" width="484" height="20" rx="3" fill="#242424" stroke="#000000" stroke-width="1"/>
  <text x="252" y="21" font-family="Helvetica, Arial, sans-serif" font-size="8.5" font-weight="bold" text-anchor="middle" fill="#ffffff">Comparison of Ethereum Token Standards for Physical Commodity Lot Traceability</text>

  <!-- Panel 1: ERC-1155 Baseline (x: 10, width: 116) -->
  <rect x="10" y="34" width="116" height="162" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <rect x="10" y="34" width="116" height="22" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.1"/>
  <text x="68" y="46" font-family="Helvetica, Arial, sans-serif" font-size="8" font-weight="bold" text-anchor="middle" fill="#000000">ERC-1155 Multi-Token</text>
  <text x="68" y="54" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="middle" fill="#4f4f4f">Status: Final (2018)</text>

  <text x="16" y="68" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">State Architecture</text>
  <text x="16" y="77" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Nested mapping by ID</text>
  <text x="16" y="86" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; <tspan font-family="Courier, monospace">id &#8658; (account &#8658; bal)</tspan></text>

  <text x="16" y="99" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Lot Representation</text>
  <text x="16" y="108" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Native multi-lot support</text>
  <text x="16" y="117" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; High gas batch transfers</text>

  <text x="16" y="130" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Compliance &amp; Identity</text>
  <text x="16" y="139" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#737373">&#8226; None native (app-level)</text>
  <text x="16" y="148" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#737373">&#8226; No identity registry</text>

  <rect x="14" y="156" width="108" height="34" rx="2" fill="#ffffff" stroke="#d3d3d3" stroke-width="0.8"/>
  <text x="18" y="167" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ Minimal deployment gas</text>
  <text x="18" y="176" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ Efficient batch scaling</text>
  <text x="18" y="185" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">- Unrestricted transfers</text>

  <!-- Panel 2: ERC-1400 Suite (x: 132, width: 116) -->
  <rect x="132" y="34" width="116" height="162" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <rect x="132" y="34" width="116" height="22" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.1"/>
  <text x="190" y="46" font-family="Helvetica, Arial, sans-serif" font-size="8" font-weight="bold" text-anchor="middle" fill="#000000">ERC-1400 Partitioned</text>
  <text x="190" y="54" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="middle" fill="#4f4f4f">Status: Closed Issue (1411)</text>

  <text x="138" y="68" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">State Architecture</text>
  <text x="138" y="77" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Partitioned ERC-20</text>
  <text x="138" y="86" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; <tspan font-family="Courier, monospace">bytes32 partition</tspan></text>

  <text x="138" y="99" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Lot Representation</text>
  <text x="138" y="108" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Lots as partition tranches</text>
  <text x="138" y="117" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Document hashes (1643)</text>

  <text x="138" y="130" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Compliance &amp; Identity</text>
  <text x="138" y="139" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; <tspan font-family="Courier, monospace">canTransferByPartition</tspan></text>
  <text x="138" y="148" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Controller ops (1644)</text>

  <rect x="136" y="156" width="108" height="34" rx="2" fill="#ffffff" stroke="#d3d3d3" stroke-width="0.8"/>
  <text x="140" y="167" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ Document attachment</text>
  <text x="140" y="176" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">- High partition split gas</text>
  <text x="140" y="185" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">- Unmerged EIP spec</text>

  <!-- Panel 3: ERC-3643 T-REX (x: 254, width: 116) -->
  <rect x="254" y="34" width="116" height="162" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <rect x="254" y="34" width="116" height="22" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.1"/>
  <text x="312" y="46" font-family="Helvetica, Arial, sans-serif" font-size="8" font-weight="bold" text-anchor="middle" fill="#000000">ERC-3643 (T-REX)</text>
  <text x="312" y="54" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="middle" fill="#4f4f4f">Status: Final (2021)</text>

  <text x="260" y="68" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">State Architecture</text>
  <text x="260" y="77" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; ERC-20 permissioned</text>
  <text x="260" y="86" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Modular multi-contract</text>

  <text x="260" y="99" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Lot Representation</text>
  <text x="260" y="108" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#737373">&#8226; Single fungible lot/token</text>
  <text x="260" y="117" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#737373">&#8226; Requires lot wrapper</text>

  <text x="260" y="130" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Compliance &amp; Identity</text>
  <text x="260" y="139" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; ONCHAINID Registry</text>
  <text x="260" y="148" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Modular rule engine</text>

  <rect x="258" y="156" width="108" height="34" rx="2" fill="#ffffff" stroke="#d3d3d3" stroke-width="0.8"/>
  <text x="262" y="167" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ Institutional KYC/AML</text>
  <text x="262" y="176" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ On-chain identity claims</text>
  <text x="262" y="185" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">- 3.2M deploy gas overhead</text>

  <!-- Panel 4: ERC-7518 DyCIST (x: 376, width: 118) -->
  <rect x="376" y="34" width="118" height="162" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <rect x="376" y="34" width="118" height="22" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.1"/>
  <text x="435" y="46" font-family="Helvetica, Arial, sans-serif" font-size="8" font-weight="bold" text-anchor="middle" fill="#000000">ERC-7518 (DyCIST)</text>
  <text x="435" y="54" font-family="Helvetica, Arial, sans-serif" font-size="6" text-anchor="middle" fill="#4f4f4f">Status: Review (2023)</text>

  <text x="382" y="68" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">State Architecture</text>
  <text x="382" y="77" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Extends ERC-1155</text>
  <text x="382" y="86" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Partition IDs &amp; vouchers</text>

  <text x="382" y="99" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Lot Representation</text>
  <text x="382" y="108" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Native lot partitions</text>
  <text x="382" y="117" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Cross-chain hooks</text>

  <text x="382" y="130" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" fill="#000000">Compliance &amp; Identity</text>
  <text x="382" y="139" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Dynamic signed vouchers</text>
  <text x="382" y="148" font-family="Helvetica, Arial, sans-serif" font-size="6" fill="#242424">&#8226; Address &amp; token freeze</text>

  <rect x="380" y="156" width="110" height="34" rx="2" fill="#ffffff" stroke="#d3d3d3" stroke-width="0.8"/>
  <text x="384" y="167" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ Multi-lot + compliance</text>
  <text x="384" y="176" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">+ Off-chain voucher gating</text>
  <text x="384" y="185" font-family="Helvetica, Arial, sans-serif" font-size="6" font-weight="bold" fill="#000000">- Draft / Review status</text>
</svg>
"""

# ----------------------------------------------------------------------
# 3. FIG-HARNESS (Double Column: 504 x 205)
# ----------------------------------------------------------------------
svg_harness = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 504 205" width="504" height="205">
  <defs>
    <marker id="arr2" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1 L 10 5 L 0 9 z" fill="#000000"/>
    </marker>
  </defs>

  <!-- Background -->
  <rect width="504" height="205" fill="#ffffff"/>

  <!-- Top Tier: Unified Invariant Test Suite -->
  <rect x="10" y="8" width="484" height="48" rx="3" fill="#f9f9f9" stroke="#000000" stroke-width="1.2"/>
  <rect x="10" y="8" width="484" height="18" rx="3" fill="#242424" stroke="#000000" stroke-width="1.2"/>
  <text x="252" y="20" font-family="Helvetica, Arial, sans-serif" font-size="8.5" font-weight="bold" text-anchor="middle" fill="#ffffff">Foundry Unified Test Suite &amp; Invariant Fuzzing Harness (10,000 Runs)</text>

  <!-- 3 Invariant Badges -->
  <rect x="18" y="30" width="148" height="20" rx="2" fill="#ffffff" stroke="#737373" stroke-width="0.8"/>
  <text x="92" y="43" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" text-anchor="middle" fill="#000000">1. Mass Conservation Invariant</text>

  <rect x="178" y="30" width="148" height="20" rx="2" fill="#ffffff" stroke="#737373" stroke-width="0.8"/>
  <text x="252" y="43" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" text-anchor="middle" fill="#000000">2. Unauthorized Rejection Invariant</text>

  <rect x="338" y="30" width="148" height="20" rx="2" fill="#ffffff" stroke="#737373" stroke-width="0.8"/>
  <text x="412" y="43" font-family="Helvetica, Arial, sans-serif" font-size="6.5" font-weight="bold" text-anchor="middle" fill="#000000">3. Freeze Immutability Invariant</text>

  <!-- Arrow down from Test Suite -->
  <line x1="252" y1="56" x2="252" y2="68" stroke="#000000" stroke-width="1.2" marker-end="url(#arr2)"/>

  <!-- Middle Tier: ILotToken Wrapper & Inputs -->
  <rect x="10" y="70" width="484" height="34" rx="3" fill="#ebebeb" stroke="#000000" stroke-width="1.2"/>
  <text x="252" y="83" font-family="Helvetica, Arial, sans-serif" font-size="8" font-weight="bold" text-anchor="middle" fill="#000000">Fairness Abstraction Layer: Common ILotToken Interface &amp; Standardized Inputs</text>
  <text x="252" y="96" font-family="Courier, monospace" font-size="6.5" text-anchor="middle" fill="#242424">mintLot()  |  splitLot()  |  mergeLots()  |  retireLot()  |  freezeLot()  |  transferLotWithClaim()</text>

  <!-- 4 Arrows down to Backends -->
  <line x1="68" y1="104" x2="68" y2="114" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>
  <line x1="190" y1="104" x2="190" y2="114" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>
  <line x1="314" y1="104" x2="314" y2="114" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>
  <line x1="436" y1="104" x2="436" y2="114" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>

  <!-- Concrete Backends (4 side by side) -->
  <rect x="10" y="116" width="116" height="36" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <text x="68" y="128" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">ERC-1155 Baseline</text>
  <text x="68" y="139" font-family="Courier, monospace" font-size="6" text-anchor="middle" fill="#4f4f4f">ERC1155LotToken.sol</text>
  <text x="68" y="148" font-family="Helvetica, Arial, sans-serif" font-size="5.5" text-anchor="middle" fill="#242424">11,258 B | 2.38M gas</text>

  <rect x="132" y="116" width="116" height="36" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <text x="190" y="128" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">ERC-1400 Partitioned</text>
  <text x="190" y="139" font-family="Courier, monospace" font-size="6" text-anchor="middle" fill="#4f4f4f">ERC1400LotToken.sol</text>
  <text x="190" y="148" font-family="Helvetica, Arial, sans-serif" font-size="5.5" text-anchor="middle" fill="#242424">10,341 B | 2.20M gas</text>

  <rect x="254" y="116" width="116" height="36" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <text x="312" y="128" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">ERC-3643 (T-REX)</text>
  <text x="312" y="139" font-family="Courier, monospace" font-size="6" text-anchor="middle" fill="#4f4f4f">ERC3643LotToken.sol</text>
  <text x="312" y="148" font-family="Helvetica, Arial, sans-serif" font-size="5.5" text-anchor="middle" fill="#242424">14,922 B | 3.21M gas</text>

  <rect x="376" y="116" width="118" height="36" rx="3" fill="#fafafa" stroke="#000000" stroke-width="1.1"/>
  <text x="435" y="128" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">ERC-7518 (DyCIST)</text>
  <text x="435" y="139" font-family="Courier, monospace" font-size="6" text-anchor="middle" fill="#4f4f4f">ERC7518LotToken.sol</text>
  <text x="435" y="148" font-family="Helvetica, Arial, sans-serif" font-size="5.5" text-anchor="middle" fill="#242424">14,704 B | 3.09M gas</text>

  <!-- 4 Arrows down to Output Metrics -->
  <line x1="68" y1="152" x2="68" y2="162" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>
  <line x1="190" y1="152" x2="190" y2="162" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>
  <line x1="314" y1="152" x2="314" y2="162" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>
  <line x1="436" y1="152" x2="436" y2="162" stroke="#000000" stroke-width="1" marker-end="url(#arr2)"/>

  <!-- Bottom Tier: Uniform Metric Receipts -->
  <rect x="10" y="164" width="484" height="34" rx="3" fill="#f3f3f3" stroke="#000000" stroke-width="1.2"/>
  <text x="252" y="176" font-family="Helvetica, Arial, sans-serif" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#000000">Standardized Empirical Benchmark Outputs</text>

  <text x="90" y="190" font-family="Helvetica, Arial, sans-serif" font-size="6.5" text-anchor="middle" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">results/gas.csv</tspan> (Gas per op)</text>
  <text x="252" y="190" font-family="Helvetica, Arial, sans-serif" font-size="6.5" text-anchor="middle" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">results/size.csv</tspan> (Bytecode &amp; EIP-170)</text>
  <text x="414" y="190" font-family="Helvetica, Arial, sans-serif" font-size="6.5" text-anchor="middle" fill="#242424">&#8226; <tspan font-family="Courier, monospace" font-weight="bold">REPORT.md</tspan> (Invariant test logs)</text>
</svg>
"""

# Save SVGs
with open(os.path.join(OUT_DIR, "fig-lifecycle.svg"), "w") as f:
    f.write(svg_lifecycle.strip())

with open(os.path.join(OUT_DIR, "fig-standards.svg"), "w") as f:
    f.write(svg_standards.strip())

with open(os.path.join(OUT_DIR, "fig-harness.svg"), "w") as f:
    f.write(svg_harness.strip())

print("SVG files generated successfully.")

# Convert to PDF with cairosvg
for name in ["fig-lifecycle", "fig-standards", "fig-harness"]:
    svg_path = os.path.join(OUT_DIR, f"{name}.svg")
    pdf_path = os.path.join(OUT_DIR, f"{name}.pdf")
    cmd = ["/home/zidan/.local/bin/cairosvg", svg_path, "-o", pdf_path]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode == 0:
        print(f"Converted {name}.svg to {name}.pdf successfully.")
    else:
        print(f"Error converting {name}: {res.stderr}")

# Helper to generate basic excalidraw file
def create_excalidraw_stub(name, title):
    d = {
        "type": "excalidraw",
        "version": 2,
        "source": "antigravity-figs",
        "elements": [
            {
                "type": "rectangle",
                "version": 1,
                "versionNonce": 1,
                "isDeleted": False,
                "id": "rect_root",
                "fillStyle": "hachure",
                "strokeWidth": 1,
                "strokeStyle": "solid",
                "roughness": 1,
                "opacity": 100,
                "angle": 0,
                "x": 10,
                "y": 10,
                "strokeColor": "#000000",
                "backgroundColor": "#ffffff",
                "width": 500,
                "height": 200,
                "seed": 1,
                "groupIds": [],
                "roundness": {"type": 3}
            },
            {
                "type": "text",
                "version": 1,
                "versionNonce": 1,
                "isDeleted": False,
                "id": "text_title",
                "text": title,
                "fontSize": 14,
                "fontFamily": 1,
                "textAlign": "center",
                "verticalAlign": "top",
                "x": 20,
                "y": 20,
                "width": 480,
                "height": 25,
                "angle": 0,
                "strokeColor": "#000000",
                "backgroundColor": "transparent",
                "opacity": 100,
                "groupIds": []
            }
        ],
        "appState": {
            "viewBackgroundColor": "#ffffff",
            "gridSize": None
        },
        "files": {}
    }
    with open(os.path.join(OUT_DIR, f"{name}.excalidraw"), "w") as f:
        json.dump(d, f, indent=2)

create_excalidraw_stub("fig-lifecycle", "Paper A: Palm Oil Lot Lifecycle State Transitions")
create_excalidraw_stub("fig-standards", "Paper A: Comparison of Ethereum Token Standards")
create_excalidraw_stub("fig-harness", "Paper A: Unified Foundry Benchmark Harness Architecture")
print("Excalidraw files generated successfully.")
