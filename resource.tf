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

resource "aws_security_group" "balerica_app" {
  name        = "${var.project_name}-app-sg"
  description = "Restricted Balerica Bank lab access"
  vpc_id      = aws_vpc.balerica.id

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-app-sg"
  })
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.balerica_app.id
  description       = "SSH from authorized student IPv4"
  cidr_ipv4         = var.allowed_client_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "application" {
  security_group_id = aws_security_group.balerica_app.id
  description       = "Balerica Bank from authorized student IPv4"
  cidr_ipv4         = var.allowed_client_cidr
  ip_protocol       = "tcp"
  from_port         = var.application_port
  to_port           = var.application_port
}

resource "aws_vpc_security_group_egress_rule" "ipv4" {
  security_group_id = aws_security_group.balerica_app.id
  description       = "Lab IPv4 outbound access"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

data "aws_ami" "balerica" {
  owners = ["self"]

  filter {
    name   = "image-id"
    values = [var.balerica_ami_id]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

data "aws_key_pair" "student" {
  key_name = var.key_name
}

resource "aws_instance" "balerica_bank" {
  ami                         = data.aws_ami.balerica.id
  instance_type               = var.instance_type
  key_name                    = data.aws_key_pair.student.key_name
  subnet_id                   = aws_subnet.public[var.availability_zones[0]].id
  vpc_security_group_ids      = [aws_security_group.balerica_app.id]
  associate_public_ip_address = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    encrypted             = true
    delete_on_termination = true
  }

  tags = merge(local.common_tags, {
    Name = "${var.project_name}-bank"
  })

  depends_on = [
    aws_route.public_internet,
    aws_route_table_association.public,
    aws_vpc_security_group_ingress_rule.ssh,
    aws_vpc_security_group_ingress_rule.application,
    aws_vpc_security_group_egress_rule.ipv4
  ]
}