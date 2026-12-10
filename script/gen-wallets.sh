#!/usr/bin/env bash
# Creates six fresh testnet wallets for the roles used by this protocol.
# Keys are written only to .env and to a chmod 600 backup under ~/.config/tawf-secrets.
# This script prints addresses only. It never prints a key.
# TESTNET ONLY. Never use these wallets on mainnet and never send real funds to them.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT/.env"
EXAMPLE_FILE="$ROOT/.env.example"
BACKUP_DIR="${HOME}/.config/tawf-secrets"
BACKUP_FILE="$BACKUP_DIR/palm-oil-testnet.env"
KEY_NAMES=(
  PRIVATE_KEY_ADMIN
  PRIVATE_KEY_AGENT
  PRIVATE_KEY_ISSUER
  PRIVATE_KEY_COMPLIANCE
  PRIVATE_KEY_INVESTOR_A
  PRIVATE_KEY_INVESTOR_B
)

if [[ ! -f "$ENV_FILE" ]]; then
  cp "$EXAMPLE_FILE" "$ENV_FILE"
fi

umask 077
ITEMS="$(mktemp)"
BUNDLE="$(mktemp)"
trap 'rm -f "$ITEMS" "$BUNDLE"' EXIT

: > "$ITEMS"
for name in "${KEY_NAMES[@]}"; do
  cast wallet new --json \
    | jq -c --arg name "$name" '.[0] | {name: $name, address: .address, private_key: .private_key}' \
    >> "$ITEMS"
done
jq -s '.' "$ITEMS" > "$BUNDLE"

python3 - "$BUNDLE" "$ENV_FILE" "$BACKUP_DIR" "$BACKUP_FILE" "${KEY_NAMES[@]}" <<'PY'
import json
import os
import re
import sys

bundle_file, env_file, backup_dir, backup_file = sys.argv[1:5]
names = sys.argv[5:]
items = json.load(open(bundle_file, "r", encoding="utf-8"))
by_name = {item["name"]: item for item in items}
if set(by_name) != set(names):
    raise SystemExit("[gen-wallets] wallet name mismatch")

lines = open(env_file, "r", encoding="utf-8").read().splitlines()


def is_placeholder(value):
    value = value.strip()
    return len(value) == 0 or (value.startswith("<") and value.endswith(">"))


def key_line(name):
    pattern = re.compile(r"^" + re.escape(name) + r"\s*=")
    for index, line in enumerate(lines):
        if pattern.match(line):
            return index
    return -1


for name in names:
    index = key_line(name)
    if index >= 0 and not is_placeholder(lines[index].split("=", 1)[1]):
        raise SystemExit(f"[gen-wallets] {name} already holds a key, refusing to overwrite")

for name in names:
    line = f"{name}={by_name[name]['private_key']}"
    index = key_line(name)
    if index >= 0:
        lines[index] = line
    else:
        lines.append(line)

content = "\n".join(lines).rstrip() + "\n"
os.chmod(env_file, 0o600)
with open(env_file, "w", encoding="utf-8") as handle:
    handle.write(content)
os.makedirs(backup_dir, exist_ok=True)
with open(backup_file, "w", encoding="utf-8") as handle:
    handle.write(content)
os.chmod(backup_file, 0o600)

for name in names:
    print(f"{name}: {by_name[name]['address']}")
PY
