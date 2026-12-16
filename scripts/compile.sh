#!/usr/bin/env bash
set -euo pipefail

SOLC_BIN="${SOLC_BIN:-solc}"
OUT_DIR="${OUT_DIR:-build}"

if ! command -v "$SOLC_BIN" >/dev/null 2>&1; then
  echo "solc not found; install solc 0.8.20 or newer" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"
"$SOLC_BIN" --bin --abi --optimize src/MerkleAirdrop.sol -o "$OUT_DIR" --overwrite
echo "artifacts written to $OUT_DIR"
