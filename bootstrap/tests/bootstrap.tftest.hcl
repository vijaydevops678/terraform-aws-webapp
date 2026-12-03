# Unit tests: terraform test runs these with a mock AWS provider, no account needed.

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

run "state_bucket_is_private_encrypted_and_versioned" {
  command = plan

  assert {
    condition     = aws_s3_bucket.state.bucket == "tasks-tfstate-123456789012"
    error_message = "The bucket name should default to tasks-tfstate-<account id>."
  }

  assert {
    condition     = aws_s3_bucket_public_access_block.state.block_public_acls && aws_s3_bucket_public_access_block.state.block_public_policy && aws_s3_bucket_public_access_block.state.ignore_public_acls && aws_s3_bucket_public_access_block.state.restrict_public_buckets
    error_message = "All public access to the state bucket must be blocked."
  }

  assert {
    condition     = aws_s3_bucket_versioning.state.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be on so every state change can be recovered."
  }

  assert {
    condition     = one([for r in aws_s3_bucket_server_side_encryption_configuration.state.rule : one(r.apply_server_side_encryption_by_default).sse_algorithm]) == "AES256"
    error_message = "State must be encrypted at rest."
  }
}

run "plan_role_is_limited_to_this_repository" {
  command = plan

  assert {
    condition     = anytrue([for c in data.aws_iam_policy_document.github_assume[0].statement[0].condition : c.variable == "token.actions.githubusercontent.com:sub" && contains(c.values, "repo:vijaydevops678/terraform-aws-webapp:*")])
    error_message = "Only workflows of this repository may assume the plan role."
  }

  assert {
    condition     = endswith(aws_iam_role_policy_attachment.github_plan_read_only[0].policy_arn, ":iam::aws:policy/ReadOnlyAccess")
    error_message = "The CI role must be read-only."
  }
}

run "no_github_role_when_disabled" {
  command = plan

  variables {
    create_github_plan_role = false
  }

  assert {
    condition     = length(aws_iam_role.github_plan) == 0 && length(aws_iam_openid_connect_provider.github) == 0
    error_message = "No IAM role or OIDC provider should be created when disabled."
  }
}
