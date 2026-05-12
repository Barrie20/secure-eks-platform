# secure-eks-platform

[![CI](https://github.com/YOUR_USERNAME/secure-eks-platform/actions/workflows/ci.yml/badge.svg)](https://github.com/YOUR_USERNAME/secure-eks-platform/actions/workflows/ci.yml)
[![Security Scan](https://github.com/YOUR_USERNAME/secure-eks-platform/actions/workflows/security.yml/badge.svg)](https://github.com/YOUR_USERNAME/secure-eks-platform/actions/workflows/security.yml)
[![Terraform](https://img.shields.io/badge/IaC-Terraform-623CE4?logo=terraform)](https://www.terraform.io/)
[![Kubernetes](https://img.shields.io/badge/Orchestration-Kubernetes-326CE5?logo=kubernetes&logoColor=white)](https://kubernetes.io/)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

> Production-shaped, GitOps-driven, multi-environment Kubernetes platform on AWS with
> supply-chain security, runtime policy enforcement, observability, and disaster-recovery
> patterns. Designed and operated by a single engineer as a reference for how small
> platform teams build secure cloud-native systems.

---

## Table of contents

- [Why this project exists](#why-this-project-exists)
- [Architecture](#architecture)
- [Security model](#security-model)
- [What's inside](#whats-inside)
- [Getting started locally](#getting-started-locally-zero-cost)
- [Deploying to AWS](#deploying-to-aws-on-demand)
- [CI/CD](#cicd)
- [GitOps with Argo CD](#gitops-with-argo-cd)
- [Observability](#observability)
- [Cost model](#cost-model)
- [Runbooks and operations](#runbooks-and-operations)
- [Tearing it all down](#tearing-it-all-down)
- [Roadmap](#roadmap)
- [Further reading](#further-reading)

---

## Why this project exists

Most "DevOps portfolio" projects are `terraform apply` + `helm install nginx` with a pretty
README. Real platform engineering looks like a system of systems: application, pipelines,
infrastructure, policy, observability, cost controls, and operational runbooks, all
versioned together and governed by GitOps.

This repository is that second thing, at the smallest believable scale:

- A sample Python (FastAPI) workload packaged as a hardened OCI image.
- Infrastructure as Code (Terraform) that provisions a least-privilege AWS account footprint:
  VPC, private EKS cluster, IAM Roles for Service Accounts (IRSA), ECR, KMS, S3 state backend.
- A Helm chart for the workload, deployed by Argo CD from this repository.
- A layered security pipeline: secret scanning, SAST, IaC scanning, container scanning,
  SBOM generation, image signing with cosign, and admission-time policy enforcement
  with Kyverno.
- Observability via kube-prometheus-stack (Prometheus, Alertmanager, Grafana) and Loki.
- Runtime threat detection with Falco.
- Runbooks, ADRs, a postmortem template, and documented failure-injection exercises.

## Architecture

### High-level

```mermaid
flowchart LR
    Dev[Developer] -->|git push| GH[GitHub]
    GH -->|PR checks| CI[GitHub Actions CI]
    CI -->|SAST, IaC scan, SBOM, Trivy, cosign sign| Reg[(Amazon ECR)]
    CI -->|bump image tag| GH
    ArgoCD((Argo CD)) -->|pull| GH
    ArgoCD -->|sync| EKS[(Amazon EKS)]
    EKS -->|metrics| Prom[Prometheus]
    EKS -->|logs| Loki[Loki]
    EKS -->|events| Falco[Falco]
    Prom --> Grafana
    Loki --> Grafana
    Falco --> Alertmanager
    Prom --> Alertmanager
    Alertmanager -->|notify| OnCall[On-call channel]
```

### AWS network topology

```mermaid
flowchart TB
    subgraph AWS["AWS Account (workloads)"]
      subgraph VPC["VPC 10.0.0.0/16"]
        subgraph AZA["AZ us-east-1a"]
          PubA[Public subnet]
          PrivA[Private subnet\nEKS nodes]
        end
        subgraph AZB["AZ us-east-1b"]
          PubB[Public subnet]
          PrivB[Private subnet\nEKS nodes]
        end
        IGW[Internet Gateway]
        NAT[NAT Gateway]
        EKSCP[EKS control plane\nprivate API endpoint]
      end
      ECR[(ECR)]
      S3[(S3 tfstate + logs)]
      KMS[(KMS CMKs)]
      CW[CloudWatch Logs]
    end
    Users((Users)) --> ALB[Ingress ALB]
    ALB --> PubA
    ALB --> PubB
    PubA --> NAT
    PubB --> NAT
    NAT --> IGW
    PrivA <--> EKSCP
    PrivB <--> EKSCP
    PrivA --> ECR
    PrivA --> S3
    EKSCP --> CW
```

### CI/CD and GitOps flow

```mermaid
sequenceDiagram
    participant Dev as Developer
    participant GH as GitHub
    participant CI as GitHub Actions
    participant ECR as Amazon ECR
    participant Argo as Argo CD
    participant EKS as EKS cluster

    Dev->>GH: Open pull request
    GH->>CI: Trigger ci.yml
    CI->>CI: Lint, unit tests, SAST (Bandit)
    CI->>CI: Terraform fmt, validate, tfsec, Checkov
    CI->>CI: Build image, Trivy FS + image scan
    CI->>CI: Generate SBOM (Syft), sign (cosign keyless OIDC)
    CI->>ECR: Push image + attestations
    CI->>GH: Open PR to bump image tag in gitops/
    Dev->>GH: Merge PR
    Argo->>GH: Poll / webhook
    Argo->>EKS: Apply manifests via server-side apply
    EKS->>EKS: Kyverno admission checks
    EKS->>Argo: Health + sync status
```

## Security model

Security is layered. Any single control can fail; multiple must fail for an incident.

| Layer | Control | Tool |
|---|---|---|
| Source | Secret scanning on every PR | Gitleaks |
| Source | Dependency vulnerabilities | `pip-audit`, Dependabot |
| Code | Static analysis (SAST) | Bandit, Semgrep |
| IaC | Terraform policy scanning | tfsec, Checkov |
| Build | Base image pinned by digest, non-root, distroless runtime | Dockerfile |
| Build | Container scanning (OS + libs) | Trivy |
| Build | Software Bill of Materials | Syft |
| Build | Image signing (keyless, OIDC) | Cosign + Sigstore |
| Registry | Private registry, scan-on-push, immutable tags | ECR |
| Cluster auth | IAM federated to Kubernetes RBAC, no static kubeconfig | EKS + `aws eks get-token` |
| Cluster identity | Pods get AWS creds via IRSA, no node-wide creds | IRSA + OIDC provider |
| Admission | Block high-risk manifests (privileged, hostPath, latest tag, unsigned images) | Kyverno |
| Network | Default-deny NetworkPolicies, egress controlled | Cilium/Calico |
| Runtime | Syscall-level anomaly detection | Falco |
| Secrets | Never in Git. Pulled at runtime from Secrets Manager | External Secrets Operator |
| Data | S3 + EBS encrypted with customer-managed KMS keys | KMS |
| Audit | API server, CloudTrail, VPC flow logs shipped to central account | CloudWatch + S3 |

The detailed threat model lives in [`docs/security/threat-model.md`](docs/security/threat-model.md).

## What's inside

```
secure-eks-platform/
├── app/                        # Sample FastAPI workload
│   ├── src/
│   ├── tests/
│   ├── Dockerfile              # Multi-stage, distroless, non-root, pinned by digest
│   └── pyproject.toml
├── terraform/
│   ├── modules/
│   │   ├── network/            # VPC, subnets, NAT, flow logs
│   │   ├── eks/                # Cluster, node groups, IRSA, addons
│   │   ├── ecr/                # Private registry with scan-on-push
│   │   └── observability/      # CloudWatch log groups, KMS keys
│   └── environments/
│       ├── dev/
│       └── prod/
├── helm/
│   └── sample-api/             # Workload Helm chart
├── gitops/
│   ├── bootstrap/              # Argo CD install + App-of-Apps root
│   ├── platform/               # Cluster-level addons (Kyverno, ESO, kps, Loki, Falco)
│   └── apps/                   # Workload Applications per environment
├── policies/
│   └── kyverno/                # ClusterPolicy manifests
├── observability/
│   ├── alerts/                 # PrometheusRule definitions + SLOs
│   └── dashboards/             # Grafana JSON
├── .github/
│   ├── workflows/
│   │   ├── ci.yml              # Lint, test, SAST, IaC scan, image scan, sign, push
│   │   ├── cd.yml              # Bump image tag in gitops/ via PR
│   │   └── security.yml        # Scheduled re-scans of main
│   ├── ISSUE_TEMPLATE/
│   └── PULL_REQUEST_TEMPLATE.md
├── scripts/                    # Bootstrap, teardown, chaos experiments
├── docs/
│   ├── adr/                    # Architecture Decision Records
│   ├── runbooks/               # On-call procedures
│   ├── security/               # Threat model, SBOM notes
│   └── postmortems/            # Real and simulated incident writeups
├── Makefile
├── .pre-commit-config.yaml
└── README.md
```

## Getting started locally (zero cost)

Requirements: Docker, `kind`, `kubectl`, `helm`, `terraform`, `python` 3.11+, `make`.

```bash
# Create a local 3-node Kubernetes cluster
make local-up

# Install platform components (Kyverno, kps, Loki, Falco, Argo CD)
make platform-install

# Build and load the sample app image into kind
make app-build app-load

# Deploy the workload via Helm
make app-deploy

# Port-forward Grafana and the app
make port-forward
```

Open http://localhost:3000 for Grafana (admin / admin) and http://localhost:8080 for the API.

## Deploying to AWS (on demand)

> **Warning:** EKS control plane is ~$0.10/hour. NAT gateway is ~$0.045/hour. Expect roughly
> $5 for a short demo session. Always run `make aws-down` when done.

```bash
# 1. One-time: bootstrap the state backend (S3 + DynamoDB lock table)
make tf-bootstrap

# 2. Stand up the dev environment
make aws-up ENV=dev

# 3. Configure kubectl
make kubeconfig ENV=dev

# 4. Apply GitOps bootstrap (installs Argo CD + App-of-Apps)
make gitops-bootstrap

# 5. Tear everything down
make aws-down ENV=dev
```

## CI/CD

Every pull request runs the following gates in parallel. A single failure blocks the merge.

1. `lint` - ruff, black --check, yamllint, hadolint, shellcheck
2. `test` - pytest with coverage threshold 80%
3. `sast` - Bandit, Semgrep
4. `iac` - `terraform fmt`, `terraform validate`, tfsec, Checkov
5. `secrets` - Gitleaks
6. `container` - Build image, Trivy filesystem + image scan (fail on HIGH/CRITICAL),
   generate SBOM with Syft, push to ECR, sign with cosign keyless (GitHub OIDC)
7. `policy` - Kyverno CLI tests against chart output

On merge to `main`, `cd.yml` opens an automated PR against `gitops/apps/dev/values.yaml`
bumping the image tag. Argo CD picks up the change and rolls it out.

No long-lived AWS credentials exist in GitHub. CI authenticates via
[GitHub OIDC federation to an IAM role](docs/adr/0003-github-oidc-to-aws.md).

## GitOps with Argo CD

Argo CD runs the App-of-Apps pattern:

- `gitops/bootstrap/root-app.yaml` points Argo CD at `gitops/platform/` and `gitops/apps/`.
- `gitops/platform/` installs cluster addons: Kyverno, External Secrets Operator,
  kube-prometheus-stack, Loki, Falco.
- `gitops/apps/<env>/` contains the workload Applications, one per environment.

Drift from Git is automatically reconciled. Manual `kubectl edit` is a policy violation.

## Observability

- **Metrics:** kube-prometheus-stack. App exposes `/metrics` in Prometheus format.
  Node, kubelet, cAdvisor, kube-state-metrics, and API server metrics scraped by default.
- **Logs:** Loki with the Grafana Agent as collector. Structured JSON logs from the app.
- **Traces:** OpenTelemetry SDK wired into the FastAPI app, exporter configurable.
- **SLOs:** defined in `observability/alerts/slo.yaml`. Burn-rate alerts at 2% and 5%
  error budget per the [Google SRE multi-window method](https://sre.google/workbook/alerting-on-slos/).

Default dashboards land in Grafana at boot:
- Platform overview
- Workload SLO + latency histogram
- Cost (via kubecost exporter - optional)

## Cost model

| Item | Dev (on-demand) | Monthly if left on |
|---|---|---|
| EKS control plane | $0.10/hr | $73 |
| 2x t3.small nodes | $0.042/hr | $30 |
| NAT gateway (single AZ for dev) | $0.045/hr | $32 |
| ECR storage | ~ | $1 |
| CloudWatch logs | ~ | $2 |
| **Total if always on** |  | **~$138/mo** |
| **Total 3-hour demo** | **~$0.60** |  |

Cost-saving choices baked in:
- Single NAT gateway in dev, multi-AZ only in prod.
- Managed node group uses SPOT capacity in dev.
- CloudWatch log retention capped (14 days dev / 90 days prod).
- S3 lifecycle rules on state backend.
- `make aws-down` removes every billable resource.

See [`docs/adr/0005-cost-vs-availability-tradeoffs.md`](docs/adr/0005-cost-vs-availability-tradeoffs.md).

## Runbooks and operations

- [Incident response](docs/runbooks/incident-response.md)
- [Postmortem template](docs/postmortems/_template.md)
- Example postmortems:
  - [2026-02 Simulated etcd loss](docs/postmortems/2026-02-etcd-loss.md)
  - [2026-03 Simulated IAM misconfiguration](docs/postmortems/2026-03-irsa-misconfig.md)
- [Chaos experiments](scripts/chaos/README.md)

## Tearing it all down

```bash
make aws-down ENV=dev
make local-down
```

Everything is tagged `project=secure-eks-platform`; leftover resources can be audited with
`aws resourcegroupstaggingapi get-resources --tag-filters Key=project,Values=secure-eks-platform`.

## Roadmap

- [ ] Multi-account AWS Organizations layout (security, logging, workload)
- [ ] Centralized log archive with S3 Object Lock
- [ ] Cross-region DR for the workload
- [ ] Service mesh (Istio ambient) and mTLS-by-default
- [ ] Progressive delivery with Argo Rollouts
- [ ] FinOps: kubecost + budget alerts

## Further reading

- Google SRE book and workbook
- "Designing Data-Intensive Applications", Martin Kleppmann
- "Kubernetes Patterns", Ibryam and Huß
- AWS Well-Architected: Security pillar
- Sigstore and SLSA supply-chain frameworks

## License

Apache 2.0. See [LICENSE](LICENSE).
