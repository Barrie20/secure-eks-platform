# ADR 0003: GitHub OIDC federation to AWS (no static credentials)

## Status

Accepted

## Context

CI needs to push images to ECR and (optionally) run `terraform plan`. Traditional
approach: create an IAM user, generate access keys, store in GitHub Secrets.

Problems with static credentials:
- They never expire unless manually rotated.
- If leaked (e.g., in a log), attacker has persistent access.
- Rotation is manual and error-prone.
- Violates zero-trust principles.

## Decision

Use GitHub's OIDC identity provider federated to an AWS IAM role via
`AssumeRoleWithWebIdentity`.

## How it works

1. GitHub Actions mints a short-lived OIDC token for each workflow run.
2. The token contains claims: repo, branch, workflow, actor.
3. AWS IAM trust policy validates the token against GitHub's OIDC issuer.
4. If claims match (correct repo, correct branch), AWS issues temporary credentials.
5. Credentials expire after the workflow completes (default 1 hour).

## Trust policy (simplified)

```json
{
  "Condition": {
    "StringLike": {
      "token.actions.githubusercontent.com:sub": "repo:ORG/REPO:ref:refs/heads/main"
    }
  }
}
```

## Consequences

- No long-lived secrets in GitHub.
- Credentials are scoped to a single workflow run.
- If the repo is compromised, the attacker can only assume the role from that repo.
- Trust policy must be kept tight (branch restriction, not just repo).

## Alternatives rejected

- **IAM user + access keys:** Violates zero-trust. Rotation burden. Leak risk.
- **Self-hosted runners with instance profiles:** Adds infrastructure to manage.
  OIDC is simpler and equally secure.
