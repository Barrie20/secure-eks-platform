variable "project" {
  description = "Project identifier used in names and tags"
  type        = string
}

variable "environment" {
  description = "dev | staging | prod"
  type        = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of dev, staging, prod."
  }
}

variable "vpc_cidr" {
  description = "Primary CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability zones to span; length determines subnet count"
  type        = list(string)
}

variable "single_nat_gateway" {
  description = "Use a single NAT gateway to save cost (dev only)"
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "CloudWatch log retention for flow logs"
  type        = number
  default     = 14
}

variable "kms_key_arn" {
  description = "KMS key for encrypting flow log CloudWatch group"
  type        = string
}

variable "tags" {
  description = "Additional tags applied to every resource"
  type        = map(string)
  default     = {}
}
