# 0008. Immutable organization trail in a log-archive account

Status: Proposed

## Context

Audit logs are only useful if an attacker with admin access in a workload account, or in the
management account, cannot erase them.

## Decision

- One organization trail (all regions, global events, log-file validation) created in the
  management account.
- It delivers to a bucket in a separate `log-archive` account in the Security OU, with S3 Object
  Lock (default retention, `COMPLIANCE` mode in prod), versioning, a dedicated KMS key and a
  bucket policy limited to the trail's `aws:SourceArn`.
- An SCP denies stopping, deleting or updating trails and changing the bucket, except for the
  landing-zone Terraform role.

## Consequences

- Logs cannot be deleted before retention ends, by anyone, including root. This also means the
  bucket cannot be destroyed by Terraform; that is the point. Local and CI runs use
  `GOVERNANCE` mode and a one-day retention so Floci can be thrown away cleanly.
- The spike confirmed Floci delivers trail files to the bucket and refuses a delete under
  `COMPLIANCE` retention.
