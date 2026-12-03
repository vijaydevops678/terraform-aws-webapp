# Unit tests: terraform test runs these with a mock AWS provider, no account needed.

mock_provider "aws" {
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

variables {
  name                 = "test"
  vpc_id               = "vpc-12345678"
  alb_subnet_ids       = ["subnet-aaaa1111", "subnet-bbbb2222"]
  app_subnet_ids       = ["subnet-aaaa1111", "subnet-bbbb2222"]
  db_host              = "test-db.abc123.ap-south-1.rds.amazonaws.com"
  db_secret_arn        = "arn:aws:secretsmanager:ap-south-1:123456789012:secret:rds-db-credentials-AbCdEf"
  db_security_group_id = "sg-0123456789abcdef0"
}

run "http_only_without_certificate" {
  command = plan

  assert {
    condition     = aws_lb_listener.http.default_action[0].type == "forward"
    error_message = "Without a certificate, HTTP should forward to the app."
  }

  assert {
    condition     = length(aws_lb_listener.https) == 0 && length(aws_vpc_security_group_ingress_rule.alb_https) == 0
    error_message = "No HTTPS listener or port 443 rule without a certificate."
  }

  assert {
    condition     = aws_lb.this.drop_invalid_header_fields == true
    error_message = "The load balancer must drop invalid HTTP headers (request smuggling protection)."
  }
}

run "https_and_redirect_with_certificate" {
  command = plan

  variables {
    certificate_arn = "arn:aws:acm:ap-south-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition     = aws_lb_listener.http.default_action[0].type == "redirect" && aws_lb_listener.http.default_action[0].redirect[0].protocol == "HTTPS"
    error_message = "With a certificate, HTTP must redirect to HTTPS."
  }

  assert {
    condition     = length(aws_lb_listener.https) == 1 && startswith(aws_lb_listener.https[0].ssl_policy, "ELBSecurityPolicy-TLS13")
    error_message = "HTTPS must use a TLS 1.3 security policy."
  }
}

run "hardened_app_servers" {
  command = plan

  assert {
    condition     = aws_launch_template.app.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 (session tokens) must be required."
  }

  assert {
    condition     = aws_launch_template.app.metadata_options[0].http_put_response_hop_limit == 1
    error_message = "Hop limit 1 keeps containers away from the instance credentials."
  }

  assert {
    condition     = tostring(aws_launch_template.app.block_device_mappings[0].ebs[0].encrypted) == "true"
    error_message = "The root volume must be encrypted."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.app_from_alb.cidr_ipv4 == null && aws_vpc_security_group_ingress_rule.app_from_alb.from_port == 8000
    error_message = "App servers may only be reached from the load balancer, on port 8000."
  }

  assert {
    condition     = aws_autoscaling_group.app.health_check_type == "ELB"
    error_message = "Servers failing the load balancer health check must be replaced."
  }

  assert {
    condition     = strcontains(base64decode(aws_launch_template.app.user_data), "--read-only") && strcontains(base64decode(aws_launch_template.app.user_data), "--cap-drop ALL")
    error_message = "The container must run read-only with all capabilities dropped."
  }

  assert {
    condition     = strcontains(base64decode(aws_launch_template.app.user_data), "secretsmanager get-secret-value")
    error_message = "The database password must come from Secrets Manager at boot."
  }
}

run "restrict_to_one_ip" {
  command = plan

  variables {
    allowed_cidrs = ["203.0.113.10/32"]
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.alb_http) == 1 && contains(keys(aws_vpc_security_group_ingress_rule.alb_http), "203.0.113.10/32")
    error_message = "Only the allowed IP range may reach the load balancer."
  }
}

run "rejects_desired_above_max" {
  command = plan

  variables {
    desired_capacity = 5
  }

  expect_failures = [var.desired_capacity]
}
