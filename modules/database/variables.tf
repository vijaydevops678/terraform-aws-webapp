variable "name" {
  description = "Name prefix for every resource, for example tasks-dev."
  type        = string
}

variable "vpc_id" {
  description = "VPC to create the database security group in."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the database, in at least two Availability Zones."
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "RDS needs subnets in at least two Availability Zones."
  }
}

variable "app_security_group_id" {
  description = "Security group of the app servers: the only source allowed to connect on port 5432."
  type        = string
}

variable "engine_version" {
  description = "PostgreSQL major version."
  type        = string
  default     = "17"
}

variable "instance_class" {
  description = "Database instance size."
  type        = string
  default     = "db.t4g.micro"
}

variable "allocated_storage" {
  description = "Initial storage in GB."
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Storage autoscaling limit in GB."
  type        = number
  default     = 50
}

variable "db_name" {
  description = "Name of the database created at launch."
  type        = string
  default     = "tasks"
}

variable "username" {
  description = "Master user name. Its password is generated and stored in Secrets Manager by RDS."
  type        = string
  default     = "tasks"
}

variable "multi_az" {
  description = "Run a standby copy in a second Availability Zone (doubles the cost)."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Days of automated backups to keep (1 to 35)."
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be between 1 and 35."
  }
}

variable "deletion_protection" {
  description = "Block deleting the database. Keep true outside short-lived test environments."
  type        = bool
  default     = true
}

variable "skip_final_snapshot" {
  description = "Skip the snapshot that RDS normally takes when the database is deleted."
  type        = bool
  default     = false
}

variable "apply_immediately" {
  description = "Apply changes right away instead of in the next maintenance window."
  type        = bool
  default     = false
}
