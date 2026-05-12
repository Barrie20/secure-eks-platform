# terraform/modules/observability/main.tf
# --------------------------------------------------------------------------
# KMS keys and CloudWatch log groups used by other modules.
# Centralized here so key policies are in one place and auditable.
#
# Keys created:
#   - eks: envelope encryption of Kubernetes secrets + control-plane logs
#   - ecr: ECR image encryption
#   - logs: VPC flow logs, application logs
# --------------------------------------------------------------------------

locals {
  name = "${var.project}-${var.environment}"
  tags = merge(var.tags, {
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
    module      = "observability"
  })
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# --- KMS key for EKS secrets + control-plane logs ---------------------------

resource "aws_kms_key" "eks" {
  description             = "${local.name} EKS secrets + logs"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = merge(local.tags, { purpose = "eks" })

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "RootAccountFullAccess"
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root" }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "AllowCloudWatchLogs"
        Effect    = "Allow"
        Principal = { Service = "logs.${data.aws_region.current.name}.amazonaws.com" }
        Action = [
          "kms:Encrypt*",
          "kms:Decrypt*",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:Describe*",
        ]
        Resource  = "*"
        Condition = {
          ArnLike = {
            "kms:EncryptionContext:aws:logs:arn" = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      },
    ]
  })
}

resource "aws_kms_alias" "eks" {
  name          = "alias/${local.name}-eks"
  target_key_id = aws_kms_key.eks.key_id
}

# --- KMS key for ECR --------------------------------------------------------

resource "aws_kms_key" "ecr" {
  description             = "${local.name} ECR image encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true
  tags                    = merge(local.tags, { purpose = "ecr" })
}

resource "aws_kms_alias" "ecr" {
  name          = "alias/${local.name}-ecr"
  target_key_id = aws_kms_key.ecr.key_id
}
