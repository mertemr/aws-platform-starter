#!/usr/bin/env bash
# Shared helpers for the Floci integration checks. Source, do not run.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENDPOINT="${ENDPOINT:-https://localhost:4566}"

# Local-only credentials. These checks must never reach real AWS.
unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SESSION_TOKEN AWS_ROLE_ARN AWS_WEB_IDENTITY_TOKEN_FILE
export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
export AWS_REGION=us-east-1 AWS_DEFAULT_REGION=us-east-1
export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
export AWS_ENDPOINT_URL="$ENDPOINT" AWS_PAGER=""
export AWS_CA_BUNDLE="$ROOT/.build/local/floci-ca.pem"

PASS=0
FAIL=0

account() {
  python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' \
    "$ROOT/.build/local/accounts.json" "$1"
}

# as_role <account-id> <role-name> <cmd...>: run a command with that role's session.
as_role() {
  local acct="$1" role="$2"; shift 2
  local creds
  creds="$(aws sts assume-role --role-arn "arn:aws:iam::$acct:role/$role" \
    --role-session-name "integration-$role" \
    --query 'Credentials.[AccessKeyId,SecretAccessKey,SessionToken]' --output text)"
  read -r AK SK ST <<<"$creds"
  AWS_ACCESS_KEY_ID="$AK" AWS_SECRET_ACCESS_KEY="$SK" AWS_SESSION_TOKEN="$ST" "$@"
}

# as_root <account-id> <cmd...>: Floci maps a bare 12-digit access key to that account's root.
as_root() {
  local acct="$1"; shift
  AWS_ACCESS_KEY_ID="$acct" "$@"
}

ok()   { PASS=$((PASS + 1)); printf '  ok    %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf '  FAIL  %s\n        %s\n' "$1" "${2:-}"; }

# expect_denied <description> <cmd...>: passes only on an authorization error.
expect_denied() {
  local desc="$1"; shift
  local out
  if out="$("$@" 2>&1)"; then
    fail "$desc" "expected AccessDenied, call succeeded"
  elif grep -qE 'AccessDenied|not authorized|UnauthorizedOperation' <<<"$out"; then
    ok "$desc"
  else
    fail "$desc" "expected AccessDenied, got: $(tail -1 <<<"$out")"
  fi
}

# expect_allowed <description> <cmd...>
expect_allowed() {
  local desc="$1"; shift
  local out
  if out="$("$@" 2>&1)"; then
    ok "$desc"
  else
    fail "$desc" "$(tail -1 <<<"$out")"
  fi
}

# expect_eq <description> <expected> <actual>
expect_eq() {
  if [[ "$2" == "$3" ]]; then ok "$1"; else fail "$1" "expected '$2', got '$3'"; fi
}

summary() {
  printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
  [[ "$FAIL" -eq 0 ]]
}
