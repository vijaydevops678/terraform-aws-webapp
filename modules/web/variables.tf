variable "name" {
  description = "Name prefix for every resource, for example tasks-dev."
  type        = string
}

variable "vpc_id" {
  description = "VPC for the load balancer and the app servers."
  type        = string
}

variable "alb_subnet_ids" {
  description = "Public subnets for the load balancer (at least two Availability Zones)."
  type        = list(string)
}

variable "app_subnet_ids" {
  description = "Subnets for the app servers: private when a NAT gateway exists, otherwise public."
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Give app servers a public IP so they can reach the internet without a NAT gateway. Their security group still only accepts traffic from the load balancer."
  type        = bool
  default     = false
}

variable "allowed_cidrs" {
  description = "IPv4 ranges allowed to reach the load balancer. Use your own IP (x.x.x.x/32) to keep a test environment private."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "certificate_arn" {
  description = "ACM certificate for HTTPS. When set, HTTP redirects to HTTPS."
  type        = string
  default     = null
}

variable "instance_type" {
  description = "EC2 instance type for the app servers (x86_64)."
  type        = string
  default     = "t3.micro"
}

variable "min_size" {
  description = "Minimum number of app servers."
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Maximum number of app servers."
  type        = number
  default     = 3
}

variable "desired_capacity" {
  description = "Number of app servers to start with. Autoscaling adjusts it afterwards."
  type        = number
  default     = 2

  validation {
    condition     = var.desired_capacity >= var.min_size && var.desired_capacity <= var.max_size
    error_message = "desired_capacity must be between min_size and max_size."
  }
}

variable "cpu_target" {
  description = "Average CPU % the autoscaling group keeps the app servers at."
  type        = number
  default     = 60
}

variable "app_image" {
  description = "Container image of the Tasks API."
  type        = string
  default     = "ghcr.io/vijaydevops678/tasks-api:latest"
}

variable "db_host" {
  description = "Hostname of the PostgreSQL database."
  type        = string
}

variable "db_name" {
  description = "Database name."
  type        = string
  default     = "tasks"
}

variable "db_user" {
  description = "Database user."
  type        = string
  default     = "tasks"
}

variable "db_secret_arn" {
  description = "Secrets Manager secret with the database password (JSON with a password key)."
  type        = string
}

variable "db_security_group_id" {
  description = "Security group of the database; app servers may connect to it on port 5432."
  type        = string
}

variable "log_retention_days" {
  description = "How many days to keep the application logs."
  type        = number
  default     = 14
}

variable "deletion_protection" {
  description = "Block deleting the load balancer."
  type        = bool
  default     = true
}
