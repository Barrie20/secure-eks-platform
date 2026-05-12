variable "project" {
  description = "Project identifier"
  type        = string
}

variable "environment" {
  description = "dev | staging | prod"
  type        = string
}

variable "tags" {
  description = "Additional tags"
  type        = map(string)
  default     = {}
}
