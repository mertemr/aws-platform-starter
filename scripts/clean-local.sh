#!/usr/bin/env bash
# Forget local Floci state (account IDs, generated backend files, Terraform data dirs).
# Only touches .build/local inside this repository.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCAL_BUILD="$ROOT/.build/local"
[[ -d "$LOCAL_BUILD" ]] || exit 0
find "$LOCAL_BUILD" -mindepth 1 -delete
echo "cleared $LOCAL_BUILD"
