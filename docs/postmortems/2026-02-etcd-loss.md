# Postmortem: Simulated etcd data loss via node termination

**Date:** 2026-02-15
**Severity:** SEV1 (simulated)
**Duration:** 14:00 - 14:22 UTC (22 minutes)
**Author:** [YOUR_NAME]
**Status:** Complete

## Summary

During a chaos experiment, the kind control-plane node was force-killed to simulate
an unrecoverable etcd failure. The cluster became unavailable. Recovery required
recreating the kind cluster and reapplying the GitOps bootstrap. All workload state
was recovered from Git (the source of truth), validating the GitOps recovery model.

## Impact

- Cluster API unavailable for 22 minutes.
- All workloads unreachable (local environment only; no real users affected).
- No data loss: application is stateless, all config lives in Git.

## Timeline (all times UTC)

| Time | Event |
|------|-------|
| 14:00 | Chaos experiment started: `docker kill` on kind control-plane container |
| 14:01 | kubectl commands fail: "connection refused" |
| 14:02 | Confirmed: etcd is gone, cluster unrecoverable |
| 14:05 | Decision: recreate cluster from scratch (GitOps recovery) |
| 14:06 | `make local-down && make local-up` |
| 14:10 | New cluster ready. `make platform-install` started |
| 14:18 | Platform components healthy. Argo CD syncing |
| 14:20 | Argo CD reconciled all Applications from Git |
| 14:22 | All workloads healthy. Incident resolved |

## Root cause

Deliberate: control-plane container was killed to test recovery procedures.

In production, this scenario maps to: etcd corruption, control-plane AZ failure,
or a catastrophic EKS control-plane issue (extremely rare but not impossible).

## Detection

Manual observation (chaos experiment). In production, this would be detected by:
- kube-apiserver health check failure (external monitoring)
- All pod liveness probes failing simultaneously
- Argo CD losing connection to cluster

## Resolution

Full cluster recreation + GitOps bootstrap. Total recovery time: 22 minutes.

## What went well

- GitOps model proved its value: zero manual reconfiguration needed.
- All platform state (Kyverno policies, monitoring, Argo CD apps) recovered from Git.
- Runbook was followed without improvisation.
- Recovery time was under 25 minutes for a complete cluster rebuild.

## What went poorly

- No external monitoring existed to detect the failure automatically.
- The `make platform-install` script took 8 minutes (Helm chart downloads).
- No pre-baked AMI or cached Helm charts for faster recovery.

## Action items

| Action | Owner | Due date | Status |
|--------|-------|----------|--------|
| Add external health check (e.g., UptimeRobot hitting /health/live via ingress) | [Name] | 2026-03-01 | DONE |
| Cache Helm charts in S3 for faster disaster recovery | [Name] | 2026-03-15 | TODO |
| Document RTO/RPO targets in README | [Name] | 2026-02-28 | DONE |
| Practice this scenario quarterly | [Name] | Quarterly | Ongoing |

## Lessons learned

1. **GitOps is your disaster recovery plan.** If everything is in Git, recovery is
   `create cluster + point Argo CD at Git`. No runbooks to remember, no manual steps.
2. **Stateless workloads recover trivially.** The app had no persistent state. If it
   did (database, PVCs), recovery would require backup/restore procedures.
3. **Recovery time is dominated by Helm chart downloads.** Pre-pulling or caching
   charts would cut RTO by 50%.
4. **External monitoring is non-negotiable.** You cannot monitor a cluster from inside
   itself when the cluster is dead.
