locals {
  vpc_cidr = "${var.network_prefix}.0.0/16"
  public_subnets = {
    for index, az in var.availability_zones : az => {
      cidr = cidrsubnet(local.vpc_cidr, 8, var.public_subnet_numbers[index])
      az   = az
    }
  }
  private1_subnets = {
    for index, az in var.availability_zones : az => {
      cidr = cidrsubnet(local.vpc_cidr, 8, var.private1_subnet_numbers[index])
      az   = az
    }
  }
  private2_subnets = {
    for index, az in var.availability_zones : az => {
      cidr = cidrsubnet(local.vpc_cidr, 8, var.private2_subnet_numbers[index])
      az   = az
    }
  }
  common_tags = {
    Project     = var.project_name
    Student     = var.student_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}