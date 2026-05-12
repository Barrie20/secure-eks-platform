# ADR 0001: Use EKS over self-managed Kubernetes

## Status

Accepted

## Context

We need a Kubernetes cluster for the platform. Options:
1. Self-managed (kubeadm on EC2)
2. Amazon EKS (managed control plane)
3. ECS/Fargate (not Kubernetes)

## Decision

Use Amazon EKS.

## Rationale

- **Operational burden:** Self-managed requires patching etcd, API server, scheduler,
  and controller-manager. EKS handles this. For a small team (or solo engineer), the
  operational cost of self-managed is prohibitive.
- **Security:** EKS control plane runs in AWS-managed VPC. etcd is encrypted at rest
  by default. AWS handles CVE patching of control-plane components.
- **Integration:** Native IAM integration (IRSA), VPC CNI, ALB controller, CloudWatch.
- **Cost:** $0.10/hr for the control plane is cheaper than the engineer-hours to
  maintain a self-managed cluster.
- **Portability:** Kubernetes API is standard. Workloads are portable to GKE/AKS if
  needed. EKS-specific features (IRSA, VPC CNI) are abstracted behind Terraform modules.

## Consequences

- Vendor lock-in to AWS for the control plane (acceptable given our AWS-first strategy).
- Limited control over control-plane configuration (e.g., cannot tune API server flags).
- Must follow AWS's Kubernetes version support lifecycle (N-2 versions supported).

## Alternatives rejected

- **kubeadm:** Too much operational overhead for the team size.
- **ECS:** Not Kubernetes; limits portability and ecosystem tooling.
- **k3s:** Good for edge, but lacks enterprise support and AWS integration.
