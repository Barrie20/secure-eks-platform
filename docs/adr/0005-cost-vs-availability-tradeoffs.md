# ADR 0005: Cost vs availability tradeoffs by environment

## Status

Accepted

## Context

Running a production-equivalent environment 24/7 for development costs ~$138/month.
As a learning/portfolio project, this is wasteful. But cutting too many corners makes
the project unrealistic.

## Decision

Implement environment-specific cost knobs:

| Setting | Dev | Prod |
|---------|-----|------|
| NAT gateways | 1 (single AZ) | 1 per AZ |
| Node capacity | SPOT | ON_DEMAND |
| Node count | 2 | 3+ |
| Log retention | 14 days | 90 days |
| AZs | 2 | 3 |
| Always-on | No (spin up on demand) | Yes |

## Rationale

- **Single NAT in dev:** Saves ~$64/mo (2 fewer NATs). Tradeoff: if the NAT's AZ
  goes down, all egress fails. Acceptable in dev.
- **SPOT in dev:** Saves ~60-70% on compute. Tradeoff: nodes can be reclaimed with
  2-minute warning. Acceptable in dev; unacceptable in prod during incidents.
- **Spin-up/tear-down:** Dev environment exists only during active work. `make aws-up`
  and `make aws-down` take ~10 minutes each.

## Consequences

- Dev is not a perfect replica of prod (single NAT, SPOT, fewer AZs).
- Bugs that only manifest under multi-AZ or ON_DEMAND behavior won't be caught in dev.
- Mitigated by: prod config exists in Terraform and can be applied for periodic
  validation (e.g., before a demo or interview).

## Monthly cost comparison

| Environment | Always-on | On-demand (3 hrs/week) |
|-------------|-----------|------------------------|
| Dev | ~$138/mo | ~$2.50/mo |
| Prod | ~$280/mo | ~$5/mo |
