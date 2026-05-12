# ADR 0002: GitOps with Argo CD

## Status

Accepted

## Context

We need a deployment mechanism for Kubernetes workloads. Options:
1. `kubectl apply` from CI (push-based)
2. Helm install from CI (push-based)
3. Argo CD (pull-based GitOps)
4. Flux (pull-based GitOps)

## Decision

Use Argo CD with the App-of-Apps pattern.

## Rationale

- **Audit trail:** Every deployment is a Git commit. Rollback = revert a PR.
- **Drift detection:** Argo CD continuously reconciles. Manual `kubectl edit` is
  automatically corrected. This eliminates "works on my cluster" drift.
- **Separation of concerns:** CI builds and scans. CD deploys. Humans approve PRs.
  No CI system has cluster-admin credentials.
- **Visibility:** Argo CD UI shows sync status, health, and diff for every resource.
- **App-of-Apps:** Single root Application manages all platform and workload
  Applications. Adding a new service = adding one YAML file.

## Why Argo CD over Flux

- Argo CD has a built-in UI (useful for demos and incident triage).
- Larger community and more enterprise adoption.
- Both are CNCF graduated; either would work.

## Consequences

- Argo CD runs inside the cluster (additional resource consumption).
- Argo CD itself must be secured (RBAC, network policies, SSO in production).
- Image tag bumps require a Git commit (handled by CD workflow).

## Alternatives rejected

- **Push-based CI deploy:** CI needs cluster credentials. Credentials in CI = blast
  radius of a CI compromise includes production. Unacceptable.
- **Flux:** Equally valid but lacks built-in UI. Personal preference for Argo CD.
