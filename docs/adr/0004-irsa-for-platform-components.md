# ADR 0004: IRSA for all AWS access from pods

## Status

Accepted

## Context

Pods need AWS credentials to access services (ECR, S3, Secrets Manager, etc.).
Options:
1. Node IAM role (all pods on the node share the same permissions)
2. Static credentials in Kubernetes Secrets
3. IAM Roles for Service Accounts (IRSA)

## Decision

Use IRSA exclusively. No pod inherits permissions from the node role beyond the
minimum required for kubelet and VPC CNI.

## How IRSA works

1. EKS cluster has an OIDC provider registered with IAM.
2. A Kubernetes ServiceAccount is annotated with an IAM role ARN.
3. When a pod uses that ServiceAccount, the kubelet injects a projected token.
4. The AWS SDK exchanges the token for temporary credentials via `AssumeRoleWithWebIdentity`.
5. The IAM role's trust policy restricts which namespace + ServiceAccount can assume it.

## Rationale

- **Least privilege:** Each workload gets only the permissions it needs. A compromised
  pod cannot access resources belonging to other workloads.
- **No static credentials:** Tokens are short-lived and automatically rotated.
- **Auditability:** CloudTrail shows which ServiceAccount assumed which role.
- **Blast radius:** Compromising one pod does not grant access to the entire node's
  permissions.

## Consequences

- Every workload that needs AWS access requires a dedicated IAM role + trust policy.
- Terraform module must output the OIDC provider URL for trust policy construction.
- Developers must annotate ServiceAccounts correctly.

## Alternatives rejected

- **Node IAM role:** Violates least privilege. Every pod on the node gets every
  permission. A single compromised pod = full node-level access.
- **Static credentials:** Never expire, hard to rotate, easy to leak.
