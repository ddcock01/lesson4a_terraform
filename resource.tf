resource "aws_vpc" "balerica" {
  cidr_block           = local.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  instance_tenancy     = "default"

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-vpc"
  })
}

resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.balerica.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = true

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-public-${substr(each.key, -1, 1)}"
    Tier = "public"
  })
}

resource "aws_subnet" "private1" {
  for_each = local.private1_subnets

  vpc_id                  = aws_vpc.balerica.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-private1-${substr(each.key, -1, 1)}"
    Tier = "private1"
  })
}

resource "aws_subnet" "private2" {
  for_each = local.private2_subnets

  vpc_id                  = aws_vpc.balerica.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = false

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-private2-${substr(each.key, -1, 1)}"
    Tier = "private2"
  })
}

resource "aws_internet_gateway" "balerica" {
  vpc_id = aws_vpc.balerica.id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-igw"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.balerica.id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-public-rt"
    Tier = "public"
  })
}

resource "aws_route_table" "private1" {
  vpc_id = aws_vpc.balerica.id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-private1-rt"
    Tier = "private1"
  })
}

resource "aws_route_table" "private2" {
  vpc_id = aws_vpc.balerica.id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-private2-rt"
    Tier = "private2"
  })
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.balerica.id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private1" {
  for_each = aws_subnet.private1

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private1.id
}

resource "aws_route_table_association" "private2" {
  for_each = aws_subnet.private2

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private2.id
}