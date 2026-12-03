# Unit tests: terraform test runs these with a mock AWS provider, no account needed.

mock_provider "aws" {}

variables {
  name                  = "test"
  vpc_id                = "vpc-12345678"
  subnet_ids            = ["subnet-aaaa1111", "subnet-bbbb2222"]
  app_security_group_id = "sg-0123456789abcdef0"
}

run "secure_defaults" {
  command = plan

  assert {
    condition     = aws_db_instance.this.publicly_accessible == false
    error_message = "The database must never be publicly accessible."
  }

  assert {
    condition     = aws_db_instance.this.storage_encrypted == true
    error_message = "Database storage must be encrypted."
  }

  assert {
    condition     = aws_db_instance.this.manage_master_user_password == true
    error_message = "RDS must generate the password and keep it in Secrets Manager."
  }

  assert {
    condition     = aws_db_instance.this.deletion_protection == true && aws_db_instance.this.skip_final_snapshot == false
    error_message = "Deletion protection and a final snapshot must be on by default."
  }

  assert {
    condition     = aws_db_instance.this.iam_database_authentication_enabled == true
    error_message = "IAM database authentication should be enabled."
  }
}

run "only_app_servers_can_connect" {
  command = plan

  assert {
    condition     = aws_vpc_security_group_ingress_rule.postgres_from_app.referenced_security_group_id == var.app_security_group_id
    error_message = "Only the app servers' security group may reach the database."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.postgres_from_app.cidr_ipv4 == null
    error_message = "The database must not be opened to an IP range."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.postgres_from_app.from_port == 5432 && aws_vpc_security_group_ingress_rule.postgres_from_app.to_port == 5432
    error_message = "Only the PostgreSQL port may be open."
  }
}

run "rejects_single_subnet" {
  command = plan

  variables {
    subnet_ids = ["subnet-aaaa1111"]
  }

  expect_failures = [var.subnet_ids]
}
