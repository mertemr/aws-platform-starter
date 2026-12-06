# 0009. One shared ALB per environment

Status: Accepted (2026-12-06)

## Context

An ALB per service is simple but costs a fixed monthly fee per service and multiplies public
endpoints. In Floci every ALB shares one address, so two ALBs on port 80 conflict.

## Decision

`ecs-cluster` creates one ALB per environment with HTTPS (HTTP locally, no ACM certificate).
Each `ecs-service` adds its own target group and a listener rule (host header or path) with an
explicit priority.

## Consequences

- One ALB fee per environment, one place for TLS policy, WAF and access logs.
- Rule priorities must be unique per listener; the module takes them as input and the stack
  owns the allocation.
- Works on Floci as on AWS.
