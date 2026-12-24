#!/usr/bin/env bash
# Give every empty service secret in an environment a random value. Local stand-in for the
# rotation or operator step that sets secret values on AWS; Terraform never sees them.
#
#   scripts/seed-secrets.sh <env>
set -euo pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../tests/integration/lib.sh"

ENV="${1:?usage: scripts/seed-secrets.sh <env>}"
ACCT="$(account "workload-$ENV")"
in_env() { as_role "$ACCT" OrganizationAccountAccessRole "$@"; }

for name in $(in_env aws secretsmanager list-secrets --query "SecretList[?contains(Name, '/$ENV/')].Name" --output text); do
  if in_env aws secretsmanager get-secret-value --secret-id "$name" >/dev/null 2>&1; then
    echo "kept   $name"
  else
    # "=" because the value can start with "-", which the CLI would read as an option.
    in_env aws secretsmanager put-secret-value --secret-id "$name" \
      --secret-string="$(python3 -c 'import secrets; print(secrets.token_urlsafe(30))')" >/dev/null
    echo "seeded $name"
  fi
done
