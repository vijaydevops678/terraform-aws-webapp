variable "region" {
  description = "AWS region to deploy to."
  type        = string
  default     = "ap-south-1"
}

variable "environment" {
  description = "Environment name, used in resource names and tags."
  type        = string
  default     = "dev"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,10}$", var.environment))
    error_message = "environment must be 2-11 lowercase letters, digits or dashes."
  }
}

variable "vpc_cidr" {
  description = "IPv4 range of the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "enable_nat_gateway" {
  description = "Put the app servers in private subnets behind a NAT gateway (about 33 USD a month extra)."
  type        = bool
  default     = false
}

variable "allowed_cidrs" {
  description = "Who may reach the app. Set to [\"<your-ip>/32\"] to keep the test environment private."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "certificate_arn" {
  description = "Optional ACM certificate ARN to serve HTTPS."
  type        = string
  default     = null
}

variable "instance_type" {
  description = "EC2 instance type for the app servers."
  type        = string
  default     = "t3.micro"
}

variable "desired_capacity" {
  description = "Number of app servers to start with (1 to 3)."
  type        = number
  default     = 2
}

variable "db_instance_class" {
  description = "RDS instance size."
  type        = string
  default     = "db.t4g.micro"
}

variable "app_image" {
  description = "Container image to run (built and published by docker-app-stack)."
  type        = string
  default     = "ghcr.io/vijaydevops678/tasks-api:latest"
}
