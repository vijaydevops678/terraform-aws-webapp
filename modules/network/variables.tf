variable "name" {
  description = "Name prefix for every resource, for example tasks-dev."
  type        = string
}

variable "cidr_block" {
  description = "IPv4 range of the VPC. Must be /16 to /20."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr_block, 0)) && can(regex("/(1[6-9]|20)$", var.cidr_block))
    error_message = "cidr_block must be a valid IPv4 CIDR between /16 and /20, for example 10.0.0.0/16."
  }
}

variable "az_count" {
  description = "Number of Availability Zones to spread the subnets across."
  type        = number
  default     = 2

  validation {
    condition     = contains([2, 3], var.az_count)
    error_message = "az_count must be 2 or 3."
  }
}

variable "enable_nat_gateway" {
  description = "Create one NAT gateway so private subnets can reach the internet. Costs about 33 USD a month plus data, so it is off by default."
  type        = bool
  default     = false
}

variable "enable_flow_logs" {
  description = "Send VPC flow logs (accepted and rejected traffic) to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "How many days to keep VPC flow logs."
  type        = number
  default     = 30
}
