# Postmortem: Simulated IRSA misconfiguration causing S3 access failure

**Date:** 2026-03-08
**Severity:** SEV2 (simulated)
**Duration:** 10:15 - 10:38 UTC (23 minutes)
**Author:** [YOUR_NAME]
**Status:** Complete

## Summary

During a chaos experiment, the IRSA annotation on the sample-api ServiceAccount was
deliberately changed to reference a non-existent IAM role. The application continued
serving traffic but all AWS SDK calls (e.g., reading config from S3) returned
`AccessDenied`. The issue was detected via application error logs and a spike in 5xx
responses on the `/api/config` endpoint (simulated).

## Impact

- Partial degradation: core `/api/greet` endpoint unaffected (no AWS dependency).
- Simulated `/api/config` endpoint returned 500 for 23 minutes.
- Error rate rose from 0% to ~15% of total requests.
- SLO burn-rate alert fired at 10:17 (2 minutes after injection).

## Timeline (all times UTC)

| Time | Event |
|------|-------|
| 10:15 | Chaos injection: `kubectl annotate sa sample-api-sample-api eks.amazonaws.com/role-arn=arn:aws:iam::000000000000:role/does-not-exist --overwrite -n workloads` |
| 10:15 | Existing pods continue with cached credentials (token not yet expired) |
| 10:16 | Pod restart triggered (simulated rolling update) |
| 10:16 | New pod starts, projected token references non-existent role |
| 10:17 | `SampleAPIHighErrorBurnRate` alert fires (14.4x burn rate) |
| 10:18 | On-call acknowledges alert, opens incident channel |
| 10:20 | Grafana dashboard shows 5xx spike isolated to `/api/config` |
| 10:22 | Logs show `botocore.exceptions.ClientError: AccessDenied` |
| 10:25 | Root cause identified: ServiceAccount annotation wrong |
| 10:28 | Argo CD shows drift: SA annotation differs from Git |
| 10:30 | Fix: `kubectl annotate sa` reverted OR Argo CD self-heal triggered |
| 10:33 | Pods restarted to pick up corrected projected token |
| 10:38 | Error rate returns to 0%. Incident resolved |

## Root cause

The ServiceAccount annotation `eks.amazonaws.com/role-arn` was changed to reference
a role that does not exist. When pods restarted, the kubelet injected a projected
service account token, but `sts:AssumeRoleWithWebIdentity` failed because the role
ARN was invalid.

In production, this could happen via:
- Terraform apply with a typo in the role ARN
- Manual `kubectl edit` (which Argo CD would catch and revert)
- IAM role deleted without updating the Kubernetes ServiceAccount

## Detection

- **Primary:** SLO burn-rate alert fired within 2 minutes.
- **Secondary:** Application structured logs showed `AccessDenied` errors.
- **Tertiary:** Argo CD drift detection showed the SA annotation differed from Git.

## Resolution

Argo CD self-heal reverted the annotation to the Git-defined value. Pods were
restarted to pick up the corrected projected token.

## What went well

- SLO alert fired in 2 minutes (within target).
- Structured logs made root cause obvious (exact AWS error, exact API call).
- Argo CD drift detection provided a second signal.
- Core endpoints (`/api/greet`, `/health/*`) were unaffected because they have
  no AWS dependency. Graceful degradation worked.

## What went poorly

- Existing pods continued serving errors for ~5 minutes before restart.
  The readiness probe did not fail because it checks `/health/ready`, which
  does not exercise the AWS SDK path.
- No automated rollback: required human to confirm Argo CD self-heal or manual fix.

## Action items

| Action | Owner | Due date | Status |
|--------|-------|----------|--------|
| Add readiness check that validates AWS credential availability | [Name] | 2026-03-15 | TODO |
| Add Kyverno policy to validate IRSA annotation format | [Name] | 2026-03-20 | TODO |
| Document IRSA troubleshooting in runbook | [Name] | 2026-03-10 | DONE |
| Add integration test that exercises AWS SDK path | [Name] | 2026-03-22 | TODO |

## Lessons learned

1. **Readiness probes must exercise critical dependencies.** A probe that only checks
   "is the process alive" misses dependency failures. Add a lightweight AWS call
   (e.g., `sts:GetCallerIdentity`) to the readiness check if AWS is a hard dependency.
2. **IRSA failures are silent until the token is used.** The pod starts fine; the
   failure only manifests when the SDK makes an API call. This makes detection harder.
3. **Argo CD self-heal is your safety net against drift.** Without it, this manual
   annotation change would have persisted until someone noticed.
4. **Graceful degradation works.** Endpoints without AWS dependencies continued
   serving. Design services so that optional dependencies fail gracefully.
