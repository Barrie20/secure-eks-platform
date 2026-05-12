# Chaos Experiments

Deliberate failure injection to validate resilience and practice incident response.

## Why

> "If you haven't tested your recovery, you don't have recovery."

These experiments are designed to be run in the **local kind cluster** or a
**non-production EKS environment**. Never run chaos in prod without a formal
game day plan.

## Experiments

### 1. Pod kill

Simulate a pod crash. Validates that the Deployment controller recreates it and
the PDB prevents full unavailability.

```bash
kubectl delete pod -n workloads -l app.kubernetes.io/name=sample-api --wait=false
```

**Expected:** One pod terminates. HPA maintains desired count. No user-visible
error if >1 replica was running.

### 2. Node drain

Simulate a node failure or maintenance event.

```bash
kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data
```

**Expected:** Pods reschedule to remaining nodes. PDB prevents draining below
`minAvailable`. Service stays up.

### 3. Network partition (NetworkPolicy)

Apply a deny-all policy to simulate network failure between services.

```bash
kubectl apply -f scripts/chaos/deny-all-egress.yaml
```

**Expected:** App returns 503 on readiness probe (if it depends on external
services). Kubernetes stops sending traffic. Alerts fire within 2 minutes.

### 4. CPU stress

Inject CPU pressure to test HPA scaling.

```bash
kubectl run stress --image=progrium/stress --restart=Never -- --cpu 4 --timeout 120s
```

**Expected:** HPA scales up sample-api replicas. CPU alerts fire. After stress
ends, HPA scales back down after stabilization window.

## Postmortem practice

After each experiment:
1. Copy `docs/postmortems/_template.md`
2. Fill in timeline, impact, root cause, action items
3. Commit as evidence of operational maturity
