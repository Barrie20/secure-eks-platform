# Terraform

## Layout

```
terraform/
├── modules/
│   ├── network/         # VPC, subnets, NAT, flow logs
│   ├── eks/             # Cluster, node groups, IRSA, addons
│   ├── ecr/             # Private registry with scan-on-push + lifecycle
│   └── observability/   # KMS keys + CloudWatch log groups
└── environments/
    ├── dev/
    └── prod/
```

Modules are composition units. Environments compose modules and are the only
places with `terraform init`/`apply`. This avoids the classic mistake of having
state split across modules.

## State backend

Remote state in S3 with DynamoDB locking. Bootstrap once per account:

```bash
make tf-bootstrap
```

This creates:

- `s3://<account>-<region>-secure-eks-platform-tfstate` with versioning, encryption, and
  public access blocked.
- DynamoDB table `secure-eks-platform-tflock` with `LockID` primary key.

## Conventions

- Variables are typed and documented. No bare `string` without a description.
- Resources are tagged with `project`, `environment`, `owner`, `managed_by=terraform`.
  Tags are the #1 tool for cost attribution and incident triage. They are not optional.
- Outputs are the only supported integration surface between modules and environments.
- No `count` on resources that hold state. Use `for_each` with stable keys. `count`
  churn has destroyed more production data than any human.

## Scanning

`tfsec` and `Checkov` run in pre-commit and CI. Suppressions require a comment and
an ADR link.
