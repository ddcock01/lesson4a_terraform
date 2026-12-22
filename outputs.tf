output "vpc_id" {
  description = "Terraform-managed Balerica VPC ID"
  value       = aws_vpc.balerica.id
}

output "vpc_cidr" {
  description = "Balerica VPC IPv4 CIDR"
  value       = aws_vpc.balerica.cidr_block
}

output "public_subnet_ids" {
  value = { for az, subnet in aws_subnet.public : az => subnet.id }
}

output "private1_subnet_ids" {
  value = { for az, subnet in aws_subnet.private1 : az => subnet.id }
}

output "private2_subnet_ids" {
  value = { for az, subnet in aws_subnet.private2 : az => subnet.id }
}

output "internet_gateway_id" {
  description = "Balerica VPC Internet Gateway ID"
  value       = aws_internet_gateway.balerica.id
}

output "public_route_table_id" {
  value = aws_route_table.public.id
}

output "private1_route_table_id" {
  value = aws_route_table.private1.id
}

output "private2_route_table_id" {
  value = aws_route_table.private2.id
}