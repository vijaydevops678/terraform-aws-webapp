output "app_url" {
  description = "Open this in a browser: try /api/tasks. Allow 3-5 minutes after apply for the servers to start."
  value       = module.web.app_url
}

output "database_endpoint" {
  description = "Hostname of the PostgreSQL database (private, not reachable from the internet)."
  value       = module.database.address
}

output "database_secret_arn" {
  description = "Secrets Manager secret with the database password."
  value       = module.database.master_secret_arn
}

output "autoscaling_group_name" {
  description = "Auto Scaling group of the app servers."
  value       = module.web.autoscaling_group_name
}

output "app_log_group" {
  description = "CloudWatch log group with the container logs."
  value       = module.web.log_group_name
}

output "nat_gateway_enabled" {
  description = "Whether the app servers run in private subnets behind a NAT gateway."
  value       = module.network.nat_gateway_enabled
}
