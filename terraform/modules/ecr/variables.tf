variable "project" {
  description = "Project identifier"
  type        = string
}

variable "environment" {
  description = "dev | staging | prod"
  type        = string
}

variable "kms_key_arn" {
  description = "KMS key for ECR image encryption"
  type        = string
}

variable "ci_role_arn" {
  description = "IAM role ARN used by CI to push images"
  type        = string
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}
