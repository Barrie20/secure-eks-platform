# Security policy

## Supported versions

Only the `main` branch is supported. There are no release tags.

## Reporting a vulnerability

Please report security issues privately to `security@your-domain.example`.
Do not file public issues or PRs. Expect an acknowledgement within 72 hours.

## Scope

- Source code in this repository
- Helm charts and Kubernetes manifests under `helm/` and `gitops/`
- Terraform modules under `terraform/modules/`

## Out of scope

- Third-party dependencies (report upstream)
- Denial-of-service attacks against demo environments

## Security controls

A non-exhaustive list:

- Gitleaks on every commit and pull request
- Bandit and Semgrep SAST
- tfsec and Checkov on Terraform
- Trivy on container images
- Syft-generated SBOMs attached to releases
- Cosign keyless signing of images via GitHub OIDC
- Kyverno ClusterPolicies enforce signed images, no privileged pods, no `:latest` tags
- IRSA for pod-level AWS permissions
- Default-deny NetworkPolicies in workload namespaces
- Falco runtime monitoring with alerting to Alertmanager

See [`docs/security/threat-model.md`](docs/security/threat-model.md).
