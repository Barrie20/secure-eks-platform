# Runbook: IRSA Troubleshooting

## Symptoms

- Application logs show `AccessDenied` or `ExpiredTokenException` from AWS SDK.
- Pod starts successfully but fails when making AWS API calls.
- `sts:AssumeRoleWithWebIdentity` errors in CloudTrail.

## Diagnosis steps

### 1. Verify ServiceAccount annotation

```bash
kubectl get sa <sa-name> -n <namespace> -o yaml
```

Check that `eks.amazonaws.com/role-arn` is set and the ARN is correct.

### 2. Verify projected token is mounted

```bash
kubectl exec -n <namespace> <pod> -- ls /var/run/secrets/eks.amazonaws.com/serviceaccount/
```

You should see a `token` file. If not, the ServiceAccount annotation is missing or
the EKS pod identity webhook is not running.

### 3. Verify the IAM role trust policy

```bash
aws iam get-role --role-name <role-name> --query 'Role.AssumeRolePolicyDocument'
```

The trust policy must:
- Allow `sts:AssumeRoleWithWebIdentity`
- Reference the correct OIDC provider ARN
- Match the correct `system:serviceaccount:<namespace>:<sa-name>` in the condition

### 4. Verify the OIDC provider exists

```bash
aws eks describe-cluster --name <cluster-name> --query 'cluster.identity.oidc.issuer'
aws iam list-open-id-connect-providers
```

The issuer URL from the cluster must match a registered OIDC provider in IAM.

### 5. Test from inside the pod

```bash
kubectl exec -n <namespace> <pod> -- aws sts get-caller-identity
```

If this returns the expected role ARN, IRSA is working. If it returns the node role
or fails, the issue is in steps 1-4.

## Common failure modes

| Failure | Cause | Fix |
|---------|-------|-----|
| `AccessDenied` on `AssumeRoleWithWebIdentity` | Trust policy mismatch | Fix namespace/SA in trust policy condition |
| `InvalidIdentityToken` | OIDC provider thumbprint wrong | Recreate OIDC provider with correct thumbprint |
| No token file in pod | SA not annotated | Add `eks.amazonaws.com/role-arn` annotation |
| Pod uses node role instead of IRSA | Old SDK version | Upgrade AWS SDK; ensure `AWS_ROLE_ARN` and `AWS_WEB_IDENTITY_TOKEN_FILE` env vars are set |
| Token expired | Pod running > 24h without refresh | Restart pod; check token refresh mechanism |

## Prevention

- Terraform manages all IRSA roles and trust policies. Manual changes are detected by Argo CD.
- Kyverno policy validates that ServiceAccount annotations match expected format.
- Integration tests exercise AWS SDK paths in CI.
