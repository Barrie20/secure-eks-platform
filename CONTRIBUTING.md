# Contributing

Thanks for your interest. This repository is a personal reference platform, but the
engineering standards are non-negotiable.

## Ground rules

- Every change lands via pull request, even mine.
- PRs must pass all CI gates. No admin bypasses.
- One logical change per PR. If you are tempted to say "and also", open a second PR.
- Conventional commits. The commit history is read more often than it is written.

## Branching

- `main` is the source of truth. Argo CD reconciles from it.
- Feature branches: `feat/<short-scope>`, `fix/<short-scope>`, `chore/<short-scope>`,
  `docs/<short-scope>`, `sec/<short-scope>`.
- Rebase, do not merge, before opening the PR. Keep history linear.

## Commit messages

Conventional commits:

```
<type>(<scope>): <subject>

<body>

<footer>
```

Types: `feat`, `fix`, `chore`, `docs`, `refactor`, `test`, `perf`, `sec`, `ci`, `build`.

Example:

```
feat(eks): add IRSA for cluster-autoscaler

The previous implementation used the node IAM role, which violated
least-privilege. This commit provisions a dedicated IRSA role and
annotates the service account.

Refs: docs/adr/0004-irsa-for-platform-components.md
```

## Pull request checklist

- [ ] CI is green
- [ ] Docs updated (README, ADR, or runbook)
- [ ] No secrets, no `*.tfstate`, no `kubeconfig`
- [ ] For infra changes, `terraform plan` output attached to the PR body
- [ ] For security changes, threat-model impact noted

## Local setup

```bash
pre-commit install
make local-up
make platform-install
```

## Reporting security issues

Do not open public issues for security problems. Email `security@your-domain.example`
with details. See [SECURITY.md](SECURITY.md).
