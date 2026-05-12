# Runbook: Certificate and Secret Rotation

## IRSA tokens

IRSA projected tokens are automatically rotated by the kubelet (default: 24h expiry,
refreshed at 80% of lifetime). No manual action needed.

If tokens are not refreshing (rare):
```bash
kubectl delete pod <pod-name> -n <namespace>
```
New pod gets a fresh token on startup.

## KMS keys

KMS keys have automatic annual rotation enabled in Terraform:
```hcl
enable_key_rotation = true
```

No manual action needed. AWS handles the rotation transparently.

## ECR credentials

ECR auth tokens expire after 12 hours. The kubelet refreshes them automatically
when using the `ecr-credential-helper` or when IRSA is configured for ECR access.

## Argo CD admin password

Initial password is auto-generated. Retrieve it:
```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
```

In production, disable the admin account and use SSO (OIDC with your identity provider).

## Grafana admin password

Set via Helm values. For production, use SSO instead of local auth:
```yaml
grafana:
  grafana.ini:
    auth.generic_oauth:
      enabled: true
      # ... OIDC config
```

## Application secrets (via External Secrets Operator)

Secrets are pulled from AWS Secrets Manager. To rotate:

1. Update the secret value in AWS Secrets Manager
2. ESO polls every 60s (configurable via `refreshInterval`)
3. Kubernetes Secret is updated automatically
4. Pod restart may be needed if the app doesn't watch for file changes

Force immediate refresh:
```bash
kubectl annotate externalsecret <name> -n <namespace> force-sync=$(date +%s) --overwrite
```
