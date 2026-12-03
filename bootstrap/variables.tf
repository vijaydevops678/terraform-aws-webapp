variable "region" {
  description = "AWS region for the state bucket."
  type        = string
  default     = "ap-south-1"
}

variable "state_bucket_name" {
  description = "Name of the S3 bucket for Terraform state. Default: tasks-tfstate-<account id>."
  type        = string
  default     = null
}

variable "github_repository" {
  description = "GitHub repository (owner/name) whose workflows may run terraform plan."
  type        = string
  default     = "vijaydevops678/terraform-aws-webapp"
}

variable "create_github_plan_role" {
  description = "Create a read-only IAM role that GitHub Actions can assume with OIDC to run terraform plan."
  type        = bool
  default     = true
}
