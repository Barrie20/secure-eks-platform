# Runbook: Scaling Operations

## Horizontal Pod Autoscaler (HPA)

The sample-api HPA scales based on CPU utilization (target: 70%).

### Check current state

```bash
kubectl get hpa -n workloads
kubectl describe hpa sample-api-sample-api -n workloads
```

### Manual override (emergency)

If HPA is not scaling fast enough during a traffic spike:

```bash
kubectl scale deployment sample-api-sample-api -n workloads --replicas=10
```

Note: HPA will take back control after the stabilization window (default 5 minutes).
For a permanent change, update `values.yaml` in Git.

## Cluster Autoscaler / Karpenter

### Check if nodes are scaling

```bash
kubectl get nodes
kubectl describe nodes | grep -A5 "Conditions"
kubectl get events --field-selector reason=ScaleUp
```

### Common scaling failures

| Symptom | Cause | Fix |
|---------|-------|-----|
| Pods stuck in Pending | No capacity | Check node group max size, instance type availability |
| Nodes added but pods still Pending | Taints/tolerations mismatch | Check node labels and pod tolerations |
| Scale-down not happening | PDB blocking | Check PDB minAvailable vs current replicas |

## Vertical scaling (node size)

If workloads consistently hit memory limits:

1. Update `node_instance_types` in Terraform
2. `terraform apply` (creates new node group)
3. Drain old nodes: `kubectl drain <node> --ignore-daemonsets`
4. Verify pods rescheduled to new nodes
5. Remove old node group from Terraform

## Cost implications

| Action | Monthly cost impact |
|--------|-------------------|
| +1 t3.medium SPOT node | +$10-15/mo |
| +1 t3.medium ON_DEMAND node | +$30/mo |
| Upgrade to m5.large (SPOT) | +$20/mo per node |
| Double replica count | Minimal (if nodes have capacity) |
