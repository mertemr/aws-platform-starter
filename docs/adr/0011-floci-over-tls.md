# 0011. Call Floci over TLS, so TLS-only policies stay on locally

Status: Accepted (2026-12-23)

## Context

The state and log-archive buckets carry a `DenyInsecureTransport` statement: deny `s3:*` when
`aws:SecureTransport` is `false`. Local runs called Floci over plain HTTP. Floci 2.6.0 did not
evaluate that key, so the statement had no effect; Floci 2.7.0 does, and refuses every call to
the bucket, as AWS would. The nightly run against `floci:latest` caught it.

## Decision

- Floci runs with `FLOCI_TLS_ENABLED`, and `scripts/tf.sh` and `tests/integration/lib.sh` call
  `https://localhost:4566`. The stacks accept only an `https://` emulator URL.
- `make up` saves Floci's CA certificate to `.build/local/floci-ca.pem`, and the two scripts
  point `AWS_CA_BUNDLE` at it for their own processes. Nothing goes into the system trust store,
  and certificate verification stays on.
- The local log-archive bucket enforces TLS too. It had an exception for plain HTTP before.
- `scripts/tf.sh` also sets `AWS_ENDPOINT_URL`, so a service missing from a stack's `endpoints`
  block still goes to Floci (see Consequences).

Rejected:

- A local switch that drops the deny statement: the policy tested would not be the policy
  deployed, which ADR-0007 rules out.
- Staying on Floci 2.6.0: it keeps a statement that looks tested and is not.
- Turning certificate verification off: one more difference from AWS, for no gain.

## Consequences

- The integration checks now assert that both buckets refuse plain HTTP.
- Trusting only Floci's CA exposed a gap. The AWS provider reads bucket tags through the S3
  Control API, which no `endpoints` block listed, so local runs sent that call to the real AWS
  endpoint with the dummy keys. The three stacks with buckets now list `s3control`.
- Floci makes a new CA with each new data volume. Start it with `make up`, not with
  `docker compose up`, or the scripts stop with a message that says so.
- Floci still answers plain HTTP on the same port. Only `scripts/fetch-ca.sh` and the check that
  expects a denial use it.
