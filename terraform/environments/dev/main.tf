# terraform/environments/dev/main.tf
# --------------------------------------------------------------------------
# Dev environment: composes all modules with cost-optimized settings.
# This is the only file where `terraform apply` runs.
# --------------------------------------------------------------------------

locals {
  project     = "secure-eks-platform"
  environment = "dev"
  region      = "us-east-1"
  azs         = ["us-east-1a", "us-east-1b"]
  common_tags = {
    project     = local.project
    environment = local.environment
    owner       = "platform-team"
    managed_by  = "terraform"
  }
}

# --- Observability (KMS keys first, everything else depends on them) --------

module "observability" {
  source      = "../../modules/observability"
  project     = local.project
  environment = local.environment
  tags        = local.common_tags
}

# --- Network ----------------------------------------------------------------

module "network" {
  source             = "../../modules/network"
  project            = local.project
  environment        = local.environment
  vpc_cidr           = "10.0.0.0/16"
  azs                = local.azs
  single_nat_gateway = true # dev cost saving: $32/mo saved
  log_retention_days = 14
  kms_key_arn        = module.observability.eks_kms_key_arn
  tags               = local.common_tags
}

# --- EKS --------------------------------------------------------------------

module "eks" {
  source              = "../../modules/eks"
  project             = local.project
  environment         = local.environment
  cluster_version     = "1.29"
  vpc_id              = module.network.vpc_id
  private_subnet_ids  = module.network.private_subnet_ids
  node_instance_types = ["t3.medium"]
  node_desired_size   = 2
  node_min_size       = 1
  node_max_size       = 4
  node_capacity_type  = "SPOT" # dev: SPOT saves ~60-70%
  kms_key_arn         = module.observability.eks_kms_key_arn
  log_retention_days  = 14
  tags                = local.common_tags
}

# --- ECR --------------------------------------------------------------------

module "ecr" {
  source      = "../../modules/ecr"
  project     = local.project
  environment = local.environment
  kms_key_arn = module.observability.ecr_kms_key_arn
  ci_role_arn = aws_iam_role.github_actions.arn
  tags        = local.common_tags
}

# --- GitHub Actions OIDC federation -----------------------------------------
# This allows GitHub Actions to assume an IAM role without long-lived secrets.
# The trust policy restricts to your specific repo and branch.

resource "aws_iam_openid_connect_provider" "github" {
  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]
  tags            = local.common_tags
}

resource "aws_iam_role" "github_actions" {
  name = "${local.project}-${local.environment}-github-actions"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = "sts:AssumeRoleWithWebIdentity"
      Principal = {
        Federated = aws_iam_openid_connect_provider.github.arn
      }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        }
        StringLike = {
          # IMPORTANT: Replace YOUR_USERNAME/secure-eks-platform with your actual repo.
          "token.actions.githubusercontent.com:sub" = "repo:YOUR_USERNAME/secure-eks-platform:*"
        }
      }
    }]
  })
  tags = local.common_tags
}

# Minimal permissions for CI: push to ECR, read EKS for deploy verification.
resource "aws_iam_role_policy" "github_actions" {
  name = "ci-permissions"
  role = aws_iam_role.github_actions.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRAuth"
        Effect = "Allow"
        Action = ["ecr:GetAuthorizationToken"]
        Resource = "*"
      },
      {
        Sid    = "ECRPush"
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:PutImage",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
        ]
        Resource = module.ecr.repository_arn
      },
      {
        Sid    = "EKSDescribe"
        Effect = "Allow"
        Action = ["eks:DescribeCluster"]
        Resource = "arn:aws:eks:${local.region}:*:cluster/${local.project}-${local.environment}"
      },
    ]
  })
}
