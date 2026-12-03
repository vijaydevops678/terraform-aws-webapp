provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project     = "tasks-api"
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = "github.com/vijaydevops678/terraform-aws-webapp"
    }
  }
}

locals {
  name = "tasks-${var.environment}"
}

module "network" {
  source = "../../modules/network"

  name               = local.name
  cidr_block         = var.vpc_cidr
  az_count           = 2
  enable_nat_gateway = var.enable_nat_gateway
  enable_flow_logs   = true
}

module "database" {
  source = "../../modules/database"

  name                  = local.name
  vpc_id                = module.network.vpc_id
  subnet_ids            = module.network.private_subnet_ids
  app_security_group_id = module.web.app_security_group_id
  instance_class        = var.db_instance_class

  # A short-lived test environment: cheap, and easy to delete with terraform destroy
  multi_az              = false
  backup_retention_days = 1
  deletion_protection   = false
  skip_final_snapshot   = true
  apply_immediately     = true
}

module "web" {
  source = "../../modules/web"

  name            = local.name
  vpc_id          = module.network.vpc_id
  alb_subnet_ids  = module.network.public_subnet_ids
  allowed_cidrs   = var.allowed_cidrs
  certificate_arn = var.certificate_arn

  # Without a NAT gateway the servers sit in public subnets with a public IP, but their
  # security group only accepts traffic from the load balancer.
  app_subnet_ids   = var.enable_nat_gateway ? module.network.private_subnet_ids : module.network.public_subnet_ids
  assign_public_ip = !var.enable_nat_gateway

  instance_type    = var.instance_type
  min_size         = 1
  max_size         = 3
  desired_capacity = var.desired_capacity
  app_image        = var.app_image

  db_host              = module.database.address
  db_secret_arn        = module.database.master_secret_arn
  db_security_group_id = module.database.security_group_id

  deletion_protection = false
}
