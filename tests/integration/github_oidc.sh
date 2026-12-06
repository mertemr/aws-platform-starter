#!/usr/bin/env bash
# GitHub OIDC trust checks. Floci (IAM enforcement on) verifies a web-identity token against
# the issuer's JWKS, so inside GitHub Actions this proves the real trust policy end to end:
# GitHub signs, Floci checks the signature, aud and sub.
#
#   tests/integration/github_oidc.sh <env>
# Needs `permissions: id-token: write`. Outside Actions only the forged-token check runs.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ENV="${1:?usage: github_oidc.sh <env>}"
ACCT="$(account "workload-$ENV")"
PLAN_ROLE="arn:aws:iam::$ACCT:role/aps-gh-plan"
APPLY_ROLE="arn:aws:iam::$ACCT:role/aps-gh-apply-$ENV"

assume_web() {
  aws sts assume-role-with-web-identity --role-arn "$1" --role-session-name github-oidc-check \
    --web-identity-token "$2" --query 'AssumedRoleUser.Arn' --output text
}

# expect_rejected <description> <cmd...>: passes on InvalidIdentityToken or AccessDenied.
expect_rejected() {
  local desc="$1"; shift
  local out
  if out="$("$@" 2>&1)"; then
    fail "$desc" "token was accepted: $out"
  elif grep -qE 'InvalidIdentityToken|AccessDenied' <<<"$out"; then
    ok "$desc"
  else
    fail "$desc" "$(tail -1 <<<"$out")"
  fi
}

b64url() { python3 -c 'import base64,sys; print(base64.urlsafe_b64encode(sys.stdin.buffer.read()).rstrip(b"=").decode())'; }

echo "forged token"
NOW="$(date +%s)"
HEADER="$(printf '{"alg":"RS256","kid":"forged","typ":"JWT"}' | b64url)"
CLAIMS="$(printf '{"iss":"https://token.actions.githubusercontent.com","aud":"sts.amazonaws.com","sub":"repo:example-org/aws-platform-starter:pull_request","iat":%d,"exp":%d}' "$NOW" "$((NOW + 300))" | b64url)"
expect_rejected "a self-signed token with the right claims is refused" \
  assume_web "$PLAN_ROLE" "$HEADER.$CLAIMS.Zm9yZ2Vk"

if [[ -z "${ACTIONS_ID_TOKEN_REQUEST_URL:-}" ]]; then
  echo "not in GitHub Actions: skipping the checks that need a real GitHub token"
  summary
  exit $?
fi

echo "real GitHub token (event: $GITHUB_EVENT_NAME)"
TOKEN="$(curl -sS -H "Authorization: bearer $ACTIONS_ID_TOKEN_REQUEST_TOKEN" \
  "$ACTIONS_ID_TOKEN_REQUEST_URL&audience=sts.amazonaws.com" | python3 -c 'import json,sys; print(json.load(sys.stdin)["value"])')"
SUB="$(cut -d. -f2 <<<"$TOKEN" | python3 -c 'import base64,json,sys; s=sys.stdin.read().strip(); print(json.loads(base64.urlsafe_b64decode(s + "=" * (-len(s) % 4)))["sub"])')"
echo "        token sub: $SUB"

if [[ "$GITHUB_EVENT_NAME" == pull_request ]]; then
  expect_allowed "plan role accepts this repository's pull_request token" assume_web "$PLAN_ROLE" "$TOKEN"
else
  expect_rejected "plan role refuses a non-pull_request token" assume_web "$PLAN_ROLE" "$TOKEN"
fi
expect_rejected "apply role refuses a token without its environment" assume_web "$APPLY_ROLE" "$TOKEN"

summary
