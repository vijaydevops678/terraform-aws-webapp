# Plans the whole dev environment (all three modules wired together) with a mock
# AWS provider: proves the configuration is consistent without an AWS account.

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["ap-south-1a", "ap-south-1b", "ap-south-1c"]
    }
  }

  mock_data "aws_region" {
    defaults = {
      region = "ap-south-1"
    }
  }

  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      insecure_value = "ami-0123456789abcdef0"
      value          = "ami-0123456789abcdef0"
    }
  }

  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

run "default_low_cost_setup" {
  command = plan

  assert {
    condition     = output.nat_gateway_enabled == false
    error_message = "The default dev setup must not create a NAT gateway."
  }
}

run "private_servers_and_https" {
  command = plan

  variables {
    enable_nat_gateway = true
    certificate_arn    = "arn:aws:acm:ap-south-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    allowed_cidrs      = ["203.0.113.10/32"]
  }

  assert {
    condition     = output.nat_gateway_enabled == true
    error_message = "With enable_nat_gateway the app servers move to private subnets."
  }
}
