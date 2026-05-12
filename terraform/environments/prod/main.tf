# terraform/environments/prod/main.tf
# --------------------------------------------------------------------------
# Prod environment: same modules, production-grade settings.
# Differences from dev:
#   - Multi-AZ NAT gateways (fault isolation)
#   - ON_DEMAND nodes (SPOT can be reclaimed during incidents)
#   - Longer log retention (90 days)
#   - 3 AZs for higher availability
# --------------------------------------------------------------------------

locals {
  project     = "secure-eks-platform"
  environment = "prod"
  region      = "us-east-1"
  azs         = ["us-east-1a", "us-east-1b", "us-east-1c"]
  common_tags = {
    project     = local.project
    environment = local.environment
    owner       = "platform-team"
    managed_by  = "terraform"
  }
}

module "observability" {
  source      = "../../modules/observability"
  project     = local.project
  environment = local.environment
  tags        = local.common_tags
}

module "network" {
  source             = "../../modules/network"
  project            = local.project
  environment        = local.environment
  vpc_cidr           = "10.1.0.0/16"
  azs                = local.azs
  single_nat_gateway = false # prod: one NAT per AZ
  log_retention_days = 90
  kms_key_arn        = module.observability.eks_kms_key_arn
  tags               = local.common_tags
}

module "eks" {
  source              = "../../modules/eks"
  project             = local.project
  environment         = local.environment
  cluster_version     = "1.29"
  vpc_id              = module.network.vpc_id
  private_subnet_ids  = module.network.private_subnet_ids
  node_instance_types = ["m5.large"]
  node_desired_size   = 3
  node_min_size       = 3
  node_max_size       = 10
  node_capacity_type  = "ON_DEMAND" # prod: no SPOT interruptions
  kms_key_arn         = module.observability.eks_kms_key_arn
  log_retention_days  = 90
  tags                = local.common_tags
}
