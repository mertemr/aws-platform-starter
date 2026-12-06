#!/usr/bin/env bash
# Write the organization's IDs where scripts/tf.sh picks them up for later stacks.
# On AWS these files are committed under envs/aws/ instead (IDs are fixed there).
#
#   scripts/export-org.sh local
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:?usage: scripts/export-org.sh local|aws}"
OUT="$ROOT/.build/$TARGET"
mkdir -p "$OUT"
TF_CLI_ARGS="" "$ROOT/scripts/tf.sh" "$TARGET" 10-organization -- output -json account_ids >"$OUT/accounts.json"
TF_CLI_ARGS="" "$ROOT/scripts/tf.sh" "$TARGET" 10-organization -- output -json organization >"$OUT/organization.json"
echo "wrote $OUT/accounts.json and $OUT/organization.json"
