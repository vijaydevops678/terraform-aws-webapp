provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project    = "tasks-api"
      ManagedBy  = "terraform"
      Repository = "github.com/vijaydevops678/terraform-aws-webapp"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  bucket_name   = coalesce(var.state_bucket_name, "tasks-tfstate-${data.aws_caller_identity.current.account_id}")
  state_objects = "arn:${data.aws_partition.current.partition}:s3:::${local.bucket_name}/*"
}

# ---------- S3 bucket for Terraform state ----------

# Accepted findings:
# - SSE-S3 (AES-256) instead of a KMS key: enough for this project, and free.
# - No access logging: it needs a second bucket; versioning already keeps every state change.
#trivy:ignore:aws-s3-encryption-customer-key
#trivy:ignore:aws-s3-enable-bucket-logging
resource "aws_s3_bucket" "state" {
  bucket = local.bucket_name

  # Losing the state bucket means Terraform forgets everything it created
  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

#trivy:ignore:aws-s3-encryption-customer-key
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "state_tls_only" {
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.state_tls_only.json

  depends_on = [aws_s3_bucket_public_access_block.state]
}

# ---------- GitHub Actions: read-only role for terraform plan (OIDC, no stored keys) ----------

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_plan_role ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_assume" {
  count = var.create_github_plan_role ? 1 : 0

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github[0].arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only workflows in this one repository may assume the role
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repository}:*"]
    }
  }
}

resource "aws_iam_role" "github_plan" {
  count = var.create_github_plan_role ? 1 : 0

  name                 = "github-terraform-plan"
  description          = "Assumed by GitHub Actions in ${var.github_repository} to run terraform plan"
  assume_role_policy   = data.aws_iam_policy_document.github_assume[0].json
  max_session_duration = 3600
}

# Plan only reads the account; it can never create, change or delete resources
resource "aws_iam_role_policy_attachment" "github_plan_read_only" {
  count = var.create_github_plan_role ? 1 : 0

  role       = aws_iam_role.github_plan[0].name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/ReadOnlyAccess"
}

# Writing is needed for one thing only: the state lock file (.tflock) next to the state
data "aws_iam_policy_document" "github_state" {
  statement {
    sid       = "StateBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "StateObjectsAndLockFile"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [local.state_objects]
  }
}

resource "aws_iam_role_policy" "github_state" {
  count = var.create_github_plan_role ? 1 : 0

  name   = "terraform-state-access"
  role   = aws_iam_role.github_plan[0].id
  policy = data.aws_iam_policy_document.github_state.json
}
