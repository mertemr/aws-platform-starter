#!/usr/bin/env bash
# Service-platform checks on Floci: the example app runs on Fargate + Spot behind the shared
# ALB, gets its secrets, and nothing secret leaks into state.
#
#   tests/integration/platform.sh <env> <expected-version>
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ENV="${1:?usage: platform.sh <env> <expected-version>}"
VERSION="${2:?usage: platform.sh <env> <expected-version>}"
ACCT="$(account "workload-$ENV")"
ROLE=OrganizationAccountAccessRole
CLUSTER="aps-$ENV"
HOST="example-app.$ENV.local"
ALB="http://localhost:18080"

in_env() { as_role "$ACCT" "$ROLE" "$@"; }

TG="$(in_env aws elbv2 describe-target-groups --names example-app-tg --query 'TargetGroups[0].TargetGroupArn' --output text)"
healthy() {
  in_env aws elbv2 describe-target-health --target-group-arn "$TG" \
    --query 'length(TargetHealthDescriptions[?TargetHealth.State==`healthy`])' --output text
}

# After a rolling deploy the old tasks drain (deregistration delay) before they leave the
# target group, so "settled" means: rollout done, new version serving, old targets gone.
echo "waiting for the deployment to settle"
for _ in $(seq 1 60); do
  state="$(in_env aws ecs describe-services --cluster "$CLUSTER" --services example-app \
    --query 'services[0].[deployments[0].rolloutState,runningCount,desiredCount]' --output text)"
  read -r ROLLOUT RUNNING DESIRED <<<"$state"
  body="$(curl -s -m 3 -H "Host: $HOST" "$ALB/" || true)"
  [[ "$ROLLOUT" == COMPLETED && "$RUNNING" == "$DESIRED" && "$body" == *"\"version\":\"$VERSION\""* \
     && "$(healthy)" == "$DESIRED" ]] && break
  sleep 3
done

echo "service"
expect_eq "rollout completed" COMPLETED "$ROLLOUT"
expect_eq "running tasks match desired ($DESIRED)" "$DESIRED" "$RUNNING"

TASKS="$(in_env aws ecs list-tasks --cluster "$CLUSTER" --service-name example-app --desired-status RUNNING --query taskArns --output text)"
# shellcheck disable=SC2086
PROVIDERS="$(in_env aws ecs describe-tasks --cluster "$CLUSTER" --tasks $TASKS --query 'tasks[].capacityProviderName' --output text | tr '\t' '\n' | sort | uniq -c | awk '{print $2"="$1}' | tr '\n' ' ')"
echo "        capacity providers: $PROVIDERS"
[[ "$PROVIDERS" == *"FARGATE="* ]] && ok "on-demand base runs on FARGATE" || fail "on-demand base runs on FARGATE" "$PROVIDERS"
[[ "$PROVIDERS" == *"FARGATE_SPOT="* ]] && ok "the rest runs on FARGATE_SPOT" || fail "the rest runs on FARGATE_SPOT" "$PROVIDERS"

expect_eq "every task is a healthy ALB target, and only those" "$DESIRED" "$(healthy)"

echo "traffic through the shared ALB"
RESP="$(curl -s -m 5 -H "Host: $HOST" -w '\n%{http_code}' "$ALB/")"
expect_eq "app answers 200" 200 "$(tail -1 <<<"$RESP")"
BODY="$(head -1 <<<"$RESP")"
expect_eq "app reports version $VERSION" "$VERSION" "$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["version"])' "$BODY")"
expect_eq "both secrets were injected" "True True" \
  "$(python3 -c 'import json,sys; s=json.loads(sys.argv[1])["secrets_present"]; print(s["API_TOKEN"], s["SIGNING_KEY"])' "$BODY")"
expect_eq "unknown host gets the listener's 404" 404 "$(curl -s -o /dev/null -m 5 -w '%{http_code}' -H 'Host: nobody.local' "$ALB/")"

echo "secrets"
TOKEN="$(in_env aws secretsmanager get-secret-value --secret-id "example-app/$ENV/api-token" --query SecretString --output text)"
expect_eq "token was set outside Terraform" 40 "${#TOKEN}"
STATE="$(TF_CLI_ARGS="" "$ROOT/scripts/tf.sh" local 50-app "$ENV" -- state pull)"
if grep -qF "$TOKEN" <<<"$STATE"; then fail "secret value is not in Terraform state"; else ok "secret value is not in Terraform state"; fi
PLAN_ROLE="arn:aws:iam::$ACCT:role/aps-gh-plan"
expect_eq "plan role is denied secret values" "explicitDeny" \
  "$(in_env aws iam simulate-principal-policy --policy-source-arn "$PLAN_ROLE" --action-names secretsmanager:GetSecretValue \
      --query 'EvaluationResults[0].EvalDecision' --output text)"
POLICY="$(in_env aws iam get-role-policy --role-name example-app-execution --policy-name read-injected-secrets --query PolicyDocument --output json)"
expect_eq "execution role reads exactly two secrets and one parameter, and decrypts with one key" "ParameterStore=1 SecretsManager=2 Decrypt=1" \
  "$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); r={s["Sid"]: len(s["Resource"]) for s in d["Statement"]}; print(" ".join(f"{k}={r.get(k, 0)}" for k in ("ParameterStore", "SecretsManager", "Decrypt")))' "$POLICY")"

echo "account baseline"
expect_eq "state bucket exists in the account" "aps-tfstate-$ACCT" \
  "$(in_env aws s3api list-buckets --query "Buckets[?Name=='aps-tfstate-$ACCT'].Name" --output text)"
expect_eq "account and service budgets exist" 2 \
  "$(in_env aws budgets describe-budgets --account-id "$ACCT" --query 'length(Budgets)' --output text)"
expect_denied "CI apply role cannot be assumed without a GitHub token" \
  in_env aws sts assume-role --role-arn "arn:aws:iam::$ACCT:role/aps-gh-apply-$ENV" --role-session-name probe

summary
