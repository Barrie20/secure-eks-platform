variable "project" {
  description = "Project identifier"
  type        = string
}

variable "environment" {
  description = "dev | staging | prod"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version for EKS"
  type        = string
  default     = "1.29"
}

variable "vpc_id" {
  description = "VPC ID where the cluster lives"
  type        = string
}

variable "private_subnet_ids" {
  description = "Subnets for EKS nodes (private)"
  type        = list(string)
}

variable "node_instance_types" {
  description = "Instance types for the managed node group"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "node_desired_size" {
  description = "Desired node count"
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum node count"
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum node count"
  type        = number
  default     = 4
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT"
  type        = string
  default     = "SPOT"
}

variable "kms_key_arn" {
  description = "KMS key for envelope encryption of Kubernetes secrets"
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch log retention for control-plane logs"
  type        = number
  default     = 14
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}
