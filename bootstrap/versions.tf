terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # The bootstrap keeps its own small state locally: it creates the bucket that
  # every other state lives in, so it can't store its state there.
}
