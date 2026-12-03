output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Public subnets, one per Availability Zone."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "Private subnets, one per Availability Zone."
  value       = aws_subnet.private[*].id
}

output "availability_zones" {
  description = "Availability Zones in use."
  value       = local.azs
}

output "nat_gateway_enabled" {
  description = "Whether private subnets have internet access through a NAT gateway."
  value       = var.enable_nat_gateway
}
