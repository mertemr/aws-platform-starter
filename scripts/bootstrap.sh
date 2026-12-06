#!/usr/bin/env bash
# Create the management account's state bucket with Terraform, then move the bootstrap
# stack's own state into it. Safe to re-run: once the bucket exists it is a normal apply.
#
#   scripts/bootstrap.sh <target>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET="${1:?usage: scripts/bootstrap.sh local|aws}"
TF="$ROOT/scripts/tf.sh"
STACK_DIR="$ROOT/stacks/00-bootstrap"
OVERRIDE="$STACK_DIR/backend_override.tf"
LOCAL_STATE="$ROOT/.build/$TARGET/bootstrap.local.tfstate"

trap 'rm -f "$OVERRIDE"' EXIT

if "$TF" "$TARGET" 00-bootstrap -- init -reconfigure >/dev/null 2>&1; then
  echo "state bucket exists: normal apply"
  exec "$TF" "$TARGET" 00-bootstrap -- apply -auto-approve
fi

echo "first run: apply with local state, then migrate it into the new bucket"
mkdir -p "$(dirname "$LOCAL_STATE")"
cat > "$OVERRIDE" <<HCL
terraform {
  backend "local" {
    path = "$LOCAL_STATE"
  }
}
HCL
"$TF" "$TARGET" 00-bootstrap -- init-local-backend
"$TF" "$TARGET" 00-bootstrap -- apply -auto-approve
rm -f "$OVERRIDE"
"$TF" "$TARGET" 00-bootstrap -- init -migrate-state -force-copy
rm -f "$LOCAL_STATE" "$LOCAL_STATE.backup"
echo "bootstrap state now lives in the bucket"
