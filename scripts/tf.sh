#!/usr/bin/env bash
# Run Terraform for one stack against one target.
#
#   scripts/tf.sh <target> <stack> [env] -- <terraform args...>
#
#   target  local | aws      local = Floci on https://localhost:4566, aws = real AWS
#   stack   directory name under stacks/, e.g. 10-organization
#   env     dev | prod       for per-environment stacks (40, 50)
#           dev | prod | shared   for 20-account-baseline: the member account to baseline
#
# The script owns three things the stacks deliberately do not:
#   1. the backend configuration (bucket, key, credentials), written to .build/
#   2. which account a stack runs in, and how it gets there
#   3. the safety rails for local runs: no AWS profile, dummy keys, localhost only
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
usage() { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 2; }

[[ $# -ge 3 ]] || usage
TARGET="$1"; STACK="$2"; shift 2
ENV=""
if [[ "${1:-}" != "--" ]]; then ENV="$1"; shift; fi
[[ "${1:-}" == "--" ]] || usage
shift

STACK_DIR="$ROOT/stacks/$STACK"
[[ -d "$STACK_DIR" ]] || { echo "unknown stack: $STACK" >&2; exit 2; }
[[ "$TARGET" == local || "$TARGET" == aws ]] || { echo "unknown target: $TARGET" >&2; exit 2; }
[[ -z "$ENV" || "$ENV" =~ ^(dev|prod|shared)$ ]] || { echo "unknown env: $ENV" >&2; exit 2; }

ENDPOINT="https://localhost:4566"
REGION="us-east-1"
BUILD="$ROOT/.build/$TARGET"
mkdir -p "$BUILD"

if [[ "$TARGET" == local ]]; then
  # Never let a local run reach real AWS, whatever the shell had in it.
  unset AWS_PROFILE AWS_DEFAULT_PROFILE AWS_SESSION_TOKEN AWS_SECURITY_TOKEN \
        AWS_ROLE_ARN AWS_WEB_IDENTITY_TOKEN_FILE
  # providers.tf lists the services a stack uses. This catches any the list misses.
  export AWS_ENDPOINT_URL="$ENDPOINT"
  export AWS_ACCESS_KEY_ID=test AWS_SECRET_ACCESS_KEY=test
  export AWS_REGION="$REGION" AWS_DEFAULT_REGION="$REGION"
  export AWS_CONFIG_FILE=/dev/null AWS_SHARED_CREDENTIALS_FILE=/dev/null
  # Trust Floci's own CA, for these processes only.
  export AWS_CA_BUNDLE="$BUILD/floci-ca.pem"
  curl -fsS --cacert "$AWS_CA_BUNDLE" -o /dev/null "$ENDPOINT/_floci/health" \
    || { echo "Floci is not running on $ENDPOINT, or its CA changed (make up)" >&2; exit 1; }
fi

# --- Account resolution ----------------------------------------------------------
# On AWS the account IDs are fixed and live in envs/aws/accounts.auto.json.
# On Floci member accounts get random IDs, so 10-organization writes them to .build/.
ACCOUNTS_FILE="$BUILD/accounts.json"
[[ "$TARGET" == aws ]] && ACCOUNTS_FILE="$ROOT/envs/aws/accounts.json"

account_id() {
  [[ -f "$ACCOUNTS_FILE" ]] || { echo "missing $ACCOUNTS_FILE: apply 10-organization first" >&2; exit 1; }
  python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])' "$ACCOUNTS_FILE" "$1"
}

MGMT_ID="000000000000"
[[ "$TARGET" == aws ]] && MGMT_ID="$(account_id management)"

# Which account the stack runs in, which bucket holds its state, and its state key.
case "$STACK" in
  00-bootstrap)        ACCOUNT=management;      STATE_ACCOUNT=management;      KEY="bootstrap.tfstate" ;;
  10-organization)     ACCOUNT=management;      STATE_ACCOUNT=management;      KEY="organization.tfstate" ;;
  11-log-archive)      ACCOUNT=management;      STATE_ACCOUNT=management;      KEY="log-archive.tfstate" ;;
  20-account-baseline)
    # Run by the landing zone for every member account it vends; state stays in management.
    case "$ENV" in
      dev|prod) ACCOUNT="workload-$ENV" ;;
      shared)   ACCOUNT=shared-services ;;
      *) echo "20-account-baseline needs an account: dev | prod | shared" >&2; exit 2 ;;
    esac
    STATE_ACCOUNT=management; KEY="account-baseline/$ACCOUNT.tfstate" ;;
  30-shared-services)  ACCOUNT=shared-services; STATE_ACCOUNT=shared-services; KEY="shared-services.tfstate" ;;
  40-platform|50-app)
    [[ "$ENV" == dev || "$ENV" == prod ]] || { echo "$STACK needs an env: dev | prod" >&2; exit 2; }
    ACCOUNT="workload-$ENV"; STATE_ACCOUNT="workload-$ENV"; KEY="${STACK#*-}.tfstate" ;;
  *) echo "no account mapping for stack $STACK" >&2; exit 2 ;;
esac

TARGET_ID="$MGMT_ID"
[[ "$ACCOUNT" != management ]] && TARGET_ID="$(account_id "$ACCOUNT")"
STATE_ID="$MGMT_ID"
[[ "$STATE_ACCOUNT" != management ]] && STATE_ID="$(account_id "$STATE_ACCOUNT")"

ROLE_NAME="OrganizationAccountAccessRole"

# --- Backend configuration ---------------------------------------------------------
SUFFIX="${STACK}${ENV:+-$ENV}"
BACKEND="$BUILD/$SUFFIX.s3.tfbackend"
{
  echo "bucket       = \"aps-tfstate-$STATE_ID\""
  echo "key          = \"$KEY\""
  echo "region       = \"$REGION\""
  echo "use_lockfile = true"
  echo "encrypt      = true"
  if [[ "$TARGET" == local ]]; then
    echo "endpoints = { s3 = \"$ENDPOINT\", sts = \"$ENDPOINT\", iam = \"$ENDPOINT\" }"
    echo "use_path_style              = true"
    echo "skip_region_validation      = true"
    echo "skip_metadata_api_check     = true"
    [[ "$STATE_ACCOUNT" != management ]] && \
      echo "assume_role = { role_arn = \"arn:aws:iam::$STATE_ID:role/$ROLE_NAME\", session_name = \"terraform-backend\" }"
  fi
} > "$BACKEND"

# --- Variables passed to every stack ---------------------------------------------------
export TF_DATA_DIR="$BUILD/$SUFFIX/.terraform"
export TF_IN_AUTOMATION=1
[[ "$TARGET" == local ]] && export TF_VAR_aws_endpoint="$ENDPOINT"
export TF_VAR_account_id="$TARGET_ID"
export TF_VAR_management_account_id="$MGMT_ID"
# Local: reach member accounts through the role Organizations creates in them.
# AWS: CI already holds credentials in the target account (GitHub OIDC), so no hop.
# Landing-zone stacks on AWS hop the same way, from the management account's deployer.
if [[ "$ACCOUNT" != management ]] && [[ "$TARGET" == local || "$STACK" == 20-account-baseline ]]; then
  export TF_VAR_assume_role_arn="arn:aws:iam::$TARGET_ID:role/$ROLE_NAME"
fi
[[ -f "$ACCOUNTS_FILE" ]] && export TF_VAR_account_ids="$(cat "$ACCOUNTS_FILE")"
# Inside GitHub Actions the OIDC roles must trust the repository that is running, so the
# integration job can prove the trust policy with a real token.
[[ "$TARGET" == local ]] && export TF_VAR_github_repository="${GITHUB_REPOSITORY:-example-org/aws-platform-starter}"
# This repository uses immutable subjects, so its tokens carry the numeric IDs as well.
if [[ "$TARGET" == local && -n "${GITHUB_REPOSITORY_ID:-}" ]]; then
  export TF_VAR_github_repository_ids="{\"owner\":\"$GITHUB_REPOSITORY_OWNER_ID\",\"repository\":\"$GITHUB_REPOSITORY_ID\"}"
fi
ORG_FILE="$(dirname "$ACCOUNTS_FILE")/organization.json"
[[ -f "$ORG_FILE" ]] && export TF_VAR_organization="$(cat "$ORG_FILE")"

VARFILES=()
for f in "$ROOT/envs/$TARGET/common.tfvars" \
         "$ROOT/envs/$TARGET/$STACK.tfvars" \
         ${ENV:+"$ROOT/envs/$TARGET/$STACK.$ENV.tfvars"}; do
  [[ -f "$f" ]] && VARFILES+=("-var-file=$f")
done

cd "$STACK_DIR"
CMD="${1:-plan}"
case "$CMD" in
  init)
    shift
    exec terraform init -input=false -backend-config="$BACKEND" "$@" ;;
  init-local-backend)
    # Only for the first bootstrap apply, before the state bucket exists.
    exec terraform init -input=false -reconfigure ;;
  plan|apply|destroy|import|refresh)
    shift
    exec terraform "$CMD" -input=false "${VARFILES[@]}" "$@" ;;
  *)
    exec terraform "$@" ;;
esac
