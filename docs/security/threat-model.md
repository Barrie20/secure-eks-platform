# Threat Model

## Scope

This threat model covers the `secure-eks-platform` as deployed to AWS EKS.

## Assets

| Asset | Sensitivity | Location |
|-------|-------------|----------|
| Application source code | Medium | GitHub (private repo) |
| Container images | Medium | ECR (private, encrypted) |
| Kubernetes secrets | High | etcd (envelope-encrypted with KMS) |
| AWS credentials | Critical | IRSA (no static creds exist) |
| Terraform state | High | S3 (encrypted, versioned, access-logged) |
| Customer data (if any) | High | Not stored in this reference platform |
| Signing keys | Critical | Sigstore keyless (no keys to steal) |

## Threat actors

1. **External attacker** - Targets public endpoints, supply chain, leaked credentials.
2. **Compromised CI** - Malicious code injected via dependency or workflow.
3. **Insider (malicious or negligent)** - Engineer with cluster access.
4. **Compromised container** - Attacker gains code execution inside a pod.

## STRIDE analysis

### Spoofing

| Threat | Mitigation |
|--------|-----------|
| Attacker pushes unsigned image | Kyverno verifies cosign signature on admission |
| Attacker assumes CI role | OIDC trust policy restricts to specific repo + branch |
| Stolen kubeconfig | No static kubeconfig exists; auth via `aws eks get-token` |

### Tampering

| Threat | Mitigation |
|--------|-----------|
| Image tag overwritten with malicious image | ECR immutable tags |
| Terraform state modified | S3 versioning + DynamoDB lock + access logging |
| Kubernetes manifest drift | Argo CD self-heal reconciles to Git state |

### Repudiation

| Threat | Mitigation |
|--------|-----------|
| Unauthorized API calls | CloudTrail enabled, EKS audit logs to CloudWatch |
| Untracked deployments | All deploys via Git PR (audit trail) |

### Information Disclosure

| Threat | Mitigation |
|--------|-----------|
| Secrets in Git | Gitleaks pre-commit + CI scan |
| IMDS credential theft from pod | NetworkPolicy blocks 169.254.169.254; IRSA used instead |
| etcd backup exposure | Envelope encryption with KMS CMK |
| VPC traffic sniffing | VPC flow logs for detection; TLS/mTLS for prevention |

### Denial of Service

| Threat | Mitigation |
|--------|-----------|
| Pod resource exhaustion | Resource limits enforced by Kyverno policy |
| Node exhaustion | HPA + Cluster Autoscaler + PDB |
| API server overload | Private endpoint (no public exposure) |

### Elevation of Privilege

| Threat | Mitigation |
|--------|-----------|
| Container escape via privileged mode | Kyverno blocks privileged containers |
| Host filesystem access | Kyverno blocks hostPath mounts |
| Excessive pod permissions | IRSA scoped per service account; no node-wide role |
| Lateral movement between namespaces | Default-deny NetworkPolicies per namespace |

## Residual risks

1. **Supply chain beyond first-party code** - Base images and Helm charts from upstream.
   Mitigated by Trivy scanning and SBOM generation, but zero-day in a dependency is
   always possible.
2. **AWS account compromise** - If the root account is compromised, all controls fail.
   Mitigated by MFA, no root access keys, and SCPs (in multi-account setup).
3. **Insider with admin access** - A cluster-admin can bypass all in-cluster controls.
   Mitigated by audit logging and break-glass procedures.

## Review schedule

This threat model is reviewed quarterly or when significant architecture changes occur.
