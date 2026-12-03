terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state in S3 with native locking. Settings come from backend.hcl:
  #   terraform init -backend-config=backend.hcl
  backend "s3" {}
}
