output "app_url" {
  description = "URL of the application."
  value       = "${local.https ? "https" : "http"}://${aws_lb.this.dns_name}"
}

output "alb_dns_name" {
  description = "DNS name of the load balancer (point a CNAME or alias record here)."
  value       = aws_lb.this.dns_name
}

output "app_security_group_id" {
  description = "Security group of the app servers."
  value       = aws_security_group.app.id
}

output "autoscaling_group_name" {
  description = "Auto Scaling group running the app servers."
  value       = aws_autoscaling_group.app.name
}

output "log_group_name" {
  description = "CloudWatch log group with the container logs."
  value       = aws_cloudwatch_log_group.app.name
}
