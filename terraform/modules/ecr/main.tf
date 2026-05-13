# terraform/modules/ecr/main.tf
# --------------------------------------------------------------------------
# Private ECR repository with:
#   - Scan on push (catches CVEs before Argo CD deploys)
#   - Immutable tags (prevents overwriting a tag with a different image)
#   - Lifecycle policy (keep last 30 images, auto-expire untagged after 7 days)
#   - Encryption with KMS CMK
#
# Why immutable tags:
#   If someone pushes a malicious image to the same tag, Kubernetes won't
#   notice because the tag hasn't changed. Immutable tags make this impossible.
#   Combined with cosign verification in Kyverno, this is defense in depth.
# --------------------------------------------------------------------------

locals {
  name = "${var.project}-${var.environment}"
  tags = merge(var.tags, {
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
    module      = "ecr"
  })
}

resource "aws_ecr_repository" "this" {
  name                 = "${var.project}/sample-api"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "KMS"
    kms_key         = var.kms_key_arn
  }

  tags = local.tags
}

resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Expire untagged images after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep last 30 tagged images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["sha-"]
          countType     = "imageCountMoreThan"
          countNumber   = 30
        }
        action = { type = "expire" }
      }
    ]
  })
}

# Allow GitHub Actions OIDC role to push images.
resource "aws_ecr_repository_policy" "ci_push" {
  repository = aws_ecr_repository.this.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "AllowCIPush"
      Effect    = "Allow"
      Principal = { AWS = var.ci_role_arn }
      Action = [
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchGetImage",
        "ecr:BatchCheckLayerAvailability",
        "ecr:PutImage",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
      ]
    }]
  })
}
