#!/usr/bin/env bash
# Save the CA certificate that signs Floci's HTTPS endpoint, for AWS_CA_BUNDLE in scripts/tf.sh
# and tests/integration/lib.sh. Floci makes a new CA with every new data volume, so `make up`
# runs this each time. The download is plain HTTP, which is fine on loopback only.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/.build/local/floci-ca.pem"
mkdir -p "$(dirname "$OUT")"
curl -fsS -o "$OUT" http://localhost:4566/_floci/ca.pem
echo "wrote $OUT"
