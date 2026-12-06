# 0005. Fargate Spot with an on-demand base

Status: Accepted (2026-12-06)

## Context

Fargate Spot costs up to 70% less than Fargate but tasks can be stopped with two minutes'
notice. Stateless web services tolerate that if some capacity is always on-demand.

## Decision

`ecs-service` uses a capacity provider strategy with `FARGATE` `base = 1, weight = 1` and
`FARGATE_SPOT` `weight = 3` by default: the first task is on-demand, the rest are spread 1:3.
Prod raises the base to cover minimum traffic. The ALB deregistration delay and the container
stop timeout are set below the two-minute Spot notice. Graviton (`ARM64`) is the default
architecture for a further price cut; the image is built multi-arch.

## Consequences

- Cheaper steady state, same autoscaling behaviour.
- The spike showed Floci places tasks according to the strategy (`FARGATE, FARGATE_SPOT,
  FARGATE_SPOT` for desired 3), so the split is asserted in CI. Spot interruption itself is not
  emulated; it needs real AWS (or AWS FIS) to test.
