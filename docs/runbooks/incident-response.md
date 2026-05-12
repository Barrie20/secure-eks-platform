# Incident Response Runbook

## Severity levels

| Level | Definition | Response time | Example |
|-------|-----------|---------------|---------|
| SEV1 | Complete service outage | Immediate (page) | All pods CrashLooping, 0% availability |
| SEV2 | Degraded service | 15 min | Elevated error rate, partial failures |
| SEV3 | Non-customer-impacting | Next business day | Monitoring gap, non-critical alert |

## Incident lifecycle

### 1. Detect

- Alert fires in Alertmanager → Slack/PagerDuty
- Customer report
- Anomaly in Grafana dashboard

### 2. Triage (first 5 minutes)

```
1. Is the service actually down? Check /health/live and /health/ready.
2. What changed recently? Check Argo CD sync history, recent PRs merged.
3. Is it isolated or widespread? Check other services, other AZs.
4. Assign severity level.
5. Open incident channel (if SEV1/SEV2).
```

### 3. Mitigate (stop the bleeding)

Priority order:
1. **Rollback** - Revert the last Argo CD sync or merged PR.
2. **Scale** - If load-related, scale nodes or pods.
3. **Isolate** - If security-related, apply NetworkPolicy to contain.
4. **Redirect** - If region-related, failover traffic.

Do NOT debug while users are impacted. Stabilize first.

### 4. Diagnose

```bash
# Pod status
kubectl get pods -n workloads -o wide

# Recent events
kubectl get events -n workloads --sort-by='.lastTimestamp' | tail -20

# Logs (last 5 minutes)
kubectl logs -n workloads -l app.kubernetes.io/name=sample-api --since=5m

# Resource pressure
kubectl top nodes
kubectl top pods -n workloads

# Network connectivity
kubectl exec -n workloads <pod> -- wget -qO- http://localhost:8080/health/ready

# Argo CD sync status
kubectl get applications -n argocd
```

### 5. Resolve

- Confirm fix is deployed and metrics return to normal.
- Monitor for 15 minutes after resolution.
- Declare incident resolved in the channel.

### 6. Follow up (within 48 hours)

- Write postmortem using `docs/postmortems/_template.md`.
- Identify action items with owners and due dates.
- Schedule postmortem review meeting.
- Update runbooks if gaps were found.

## Communication template

```
[SEV{N}] {Service} - {One-line summary}

Impact: {Who is affected and how}
Status: {Investigating | Mitigating | Resolved}
Timeline:
  HH:MM - Alert fired
  HH:MM - Incident declared
  HH:MM - Root cause identified
  HH:MM - Fix deployed
  HH:MM - Monitoring confirms resolution

Next update in: {15 min | 30 min | resolved}
```

## Escalation

- If no progress in 15 minutes → escalate to senior engineer.
- If customer data at risk → escalate to security team immediately.
- If AWS service issue suspected → open AWS Support case (Business/Enterprise tier).
