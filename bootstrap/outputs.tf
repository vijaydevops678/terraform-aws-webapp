output "state_bucket" {
  description = "S3 bucket for Terraform state: put it in environments/dev/backend.hcl."
  value       = aws_s3_bucket.state.bucket
}

output "github_plan_role_arn" {
  description = "Save as the AWS_PLAN_ROLE_ARN repository variable to enable terraform plan in GitHub Actions."
  value       = var.create_github_plan_role ? aws_iam_role.github_plan[0].arn : null
}
