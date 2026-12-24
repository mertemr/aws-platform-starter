#!/usr/bin/env bash
# Landing-zone checks on Floci (IAM and SCP enforcement on): guardrails must deny.
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DEV="$(account workload-dev)"
ARCHIVE="$(account log-archive)"
ACCESS_ROLE=OrganizationAccountAccessRole
PROBE=integration-probe

echo "organization"
expect_eq "five accounts are ACTIVE" 5 \
  "$(aws organizations list-accounts --query 'length(Accounts[?State==`ACTIVE`])' --output text)"
expect_eq "workload-dev sits in Workloads/Dev" Dev \
  "$(aws organizations describe-organizational-unit --organizational-unit-id \
      "$(aws organizations list-parents --child-id "$DEV" --query 'Parents[0].Id' --output text)" \
      --query 'OrganizationalUnit.Name' --output text)"

echo "identity center"
SSO="$(aws sso-admin list-instances --query 'Instances[0].InstanceArn' --output text)"
expect_eq "four permission sets" 4 \
  "$(aws sso-admin list-permission-sets --instance-arn "$SSO" --query 'length(PermissionSets)' --output text)"
IDS="$(aws sso-admin list-instances --query 'Instances[0].IdentityStoreId' --output text)"
DEVELOPERS="$(aws identitystore list-groups --identity-store-id "$IDS" --query 'Groups[?DisplayName==`developers`].GroupId' --output text)"
expect_eq "developers have two assignments (Developer in dev, ReadOnly in prod)" 2 \
  "$(aws sso-admin list-account-assignments-for-principal --instance-arn "$SSO" \
      --principal-type GROUP --principal-id "$DEVELOPERS" --query 'length(AccountAssignments)' --output text)"

# A non-exempt admin principal in a member account, to test the SCP ceiling.
setup_probe() {
  local acct="$1"
  as_role "$acct" "$ACCESS_ROLE" aws iam create-role --role-name "$PROBE" \
    --assume-role-policy-document "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::000000000000:root\"},\"Action\":\"sts:AssumeRole\"}]}" >/dev/null 2>&1 || true
  as_role "$acct" "$ACCESS_ROLE" aws iam attach-role-policy --role-name "$PROBE" \
    --policy-arn arn:aws:iam::aws:policy/AdministratorAccess >/dev/null
}
setup_probe "$DEV"
setup_probe "$ARCHIVE"

echo "service control policies (as an admin role in workload-dev)"
expect_denied  "leave the organization"            as_role "$DEV" "$PROBE" aws organizations leave-organization
expect_denied  "use a region outside the list"      as_role "$DEV" "$PROBE" aws ssm put-parameter --region eu-central-1 --name /probe --value x --type String --overwrite
expect_allowed "use an allowed region"              as_role "$DEV" "$PROBE" aws ssm put-parameter --region us-east-1 --name /probe --value x --type String --overwrite
expect_allowed "use a global service from anywhere" as_role "$DEV" "$PROBE" aws iam list-roles --region eu-central-1 --max-items 1
expect_denied  "stop the organization trail"        as_role "$DEV" "$PROBE" aws cloudtrail stop-logging --name organization-trail
expect_denied  "rewrite the deployer role's trust"  as_role "$DEV" "$PROBE" aws iam update-assume-role-policy --role-name "$ACCESS_ROLE" \
  --policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"AWS":"*"},"Action":"sts:AssumeRole"}]}'
expect_denied  "member-account root does anything"  as_root "$DEV" aws ssm describe-parameters

echo "log archive (as an admin role in log-archive)"
BUCKET="aps-org-trail-$ARCHIVE"
KEY_ID="$(as_role "$ARCHIVE" "$ACCESS_ROLE" aws kms describe-key --key-id alias/organization-trail --query KeyMetadata.KeyId --output text)"
expect_allowed "read the trail key (control: the probe is an admin)" as_role "$ARCHIVE" "$PROBE" aws kms describe-key --key-id "$KEY_ID"
expect_allowed "read bucket versioning (control)"   as_role "$ARCHIVE" "$PROBE" aws s3api get-bucket-versioning --bucket "$BUCKET"
expect_denied "schedule deletion of the trail key"  as_role "$ARCHIVE" "$PROBE" aws kms schedule-key-deletion --key-id "$KEY_ID" --pending-window-in-days 7
expect_denied "disable the trail key"               as_role "$ARCHIVE" "$PROBE" aws kms disable-key --key-id "$KEY_ID"
expect_denied "strip the audit tag from the trail key" as_role "$ARCHIVE" "$PROBE" aws kms untag-resource --key-id "$KEY_ID" --tag-keys aps:protection
expect_denied "overwrite the audit tag value"       as_role "$ARCHIVE" "$PROBE" aws kms tag-resource --key-id "$KEY_ID" --tags TagKey=aps:protection,TagValue=none
expect_denied "suspend bucket versioning"           as_role "$ARCHIVE" "$PROBE" aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Suspended
expect_denied "delete the bucket policy"            as_role "$ARCHIVE" "$PROBE" aws s3api delete-bucket-policy --bucket "$BUCKET"

echo "TLS-only buckets (the same admin role, over plain HTTP)"
HTTP_ENDPOINT="${ENDPOINT/https:/http:}"
STATE_BUCKET="aps-tfstate-$DEV"
expect_allowed "read the state bucket over HTTPS (control)" as_role "$DEV" "$PROBE" aws s3api get-bucket-versioning --bucket "$STATE_BUCKET"
expect_denied  "read the state bucket over HTTP"    as_role "$DEV" "$PROBE" aws --endpoint-url "$HTTP_ENDPOINT" s3api get-bucket-versioning --bucket "$STATE_BUCKET"
expect_denied  "read the log bucket over HTTP"      as_role "$ARCHIVE" "$PROBE" aws --endpoint-url "$HTTP_ENDPOINT" s3api get-bucket-versioning --bucket "$BUCKET"
expect_allowed "call an API without that policy over HTTP (control)" as_role "$DEV" "$PROBE" aws --endpoint-url "$HTTP_ENDPOINT" iam list-roles --max-items 1

TMP="$(mktemp)"; echo probe >"$TMP"
VERSION="$(as_role "$ARCHIVE" "$ACCESS_ROLE" aws s3api put-object --bucket "$BUCKET" --key AWSLogs/probe.txt --body "$TMP" --query VersionId --output text)"
rm -f "$TMP"
expect_eq "new log objects get the default retention" GOVERNANCE \
  "$(as_role "$ARCHIVE" "$ACCESS_ROLE" aws s3api get-object-retention --bucket "$BUCKET" --key AWSLogs/probe.txt --query Retention.Mode --output text)"
expect_denied "delete a locked log object version"  as_role "$ARCHIVE" "$PROBE" aws s3api delete-object --bucket "$BUCKET" --key AWSLogs/probe.txt --version-id "$VERSION"

echo "CI roles per account (20-account-baseline)"
PROD="$(account workload-prod)"
plan_roles() { as_role "$1" "$ACCESS_ROLE" aws iam list-roles --query "length(Roles[?RoleName=='aps-gh-plan'])" --output text; }
expect_eq "dev has a pull-request plan role" 1 "$(plan_roles "$DEV")"
expect_eq "prod has none: PR code never gets prod credentials" 0 "$(plan_roles "$PROD")"

echo "organization trail"
expect_eq "trail is logging" True "$(aws cloudtrail get-trail-status --name organization-trail --query IsLogging --output text)"
expect_eq "trail is organization-wide and validated" "True	True	True" \
  "$(aws cloudtrail describe-trails --trail-name-list organization-trail --query 'trailList[0].[IsOrganizationTrail,IsMultiRegionTrail,LogFileValidationEnabled]' --output text)"

summary
