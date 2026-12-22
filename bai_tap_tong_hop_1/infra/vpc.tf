data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  az_a = data.aws_availability_zones.available.names[0]
  az_b = data.aws_availability_zones.available.names[1]

  subnets = {
    public-subnet-1 = {
      cidr_ipv4 = "10.0.1.0/24"
      ipv6_idx  = 0
      az        = local.az_a
      tier      = "public"
    }
    public-subnet-2 = {
      cidr_ipv4 = "10.0.2.0/24"
      ipv6_idx  = 1
      az        = local.az_b
      tier      = "public"
    }
    private-subnet-1 = {
      cidr_ipv4 = "10.0.11.0/24"
      ipv6_idx  = 2
      az        = local.az_a
      tier      = "private"
    }
    private-subnet-2 = {
      cidr_ipv4 = "10.0.12.0/24"
      ipv6_idx  = 3
      az        = local.az_b
      tier      = "private"
    }
  }
}

resource "aws_vpc" "this" {
  cidr_block                       = var.vpc_cidr
  instance_tenancy                 = "default"
  assign_generated_ipv6_cidr_block = true
  enable_dns_support               = true
  enable_dns_hostnames             = true

  tags = {
    Name = "${var.project}-vpc"
  }
}

resource "aws_subnet" "this" {
  for_each = local.subnets

  vpc_id                          = aws_vpc.this.id
  cidr_block                      = each.value.cidr_ipv4
  ipv6_cidr_block                 = cidrsubnet(aws_vpc.this.ipv6_cidr_block, 8, each.value.ipv6_idx)
  assign_ipv6_address_on_creation = false
  availability_zone               = each.value.az

  tags = {
    Name = "${var.project}-${each.key}"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.project}-igw"
  }
}

resource "aws_egress_only_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = {
    Name = "${var.project}-eigw"
  }
}

# Adopt the VPC's default route table as the private route table so the VPC has exactly 2 route tables.
resource "aws_default_route_table" "private" {
  default_route_table_id = aws_vpc.this.default_route_table_id

  route {
    ipv6_cidr_block        = "::/0"
    egress_only_gateway_id = aws_egress_only_internet_gateway.this.id
  }

  tags = {
    Name = "${var.project}-private-rt"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }

  route {
    ipv6_cidr_block = "::/0"
    gateway_id      = aws_internet_gateway.this.id
  }

  tags = {
    Name = "${var.project}-public-rt"
  }
}

resource "aws_route_table_association" "this" {
  for_each = local.subnets

  subnet_id = aws_subnet.this[each.key].id
  route_table_id = (
    each.value.tier == "public"
    ? aws_route_table.public.id
    : aws_default_route_table.private.id
  )
}

resource "aws_default_network_acl" "this" {
  default_network_acl_id = aws_vpc.this.default_network_acl_id
  subnet_ids             = [for s in aws_subnet.this : s.id]

  egress {
    protocol   = -1
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    protocol        = -1
    rule_no         = 101
    action          = "allow"
    ipv6_cidr_block = "::/0"
    from_port       = 0
    to_port         = 0
  }

  dynamic "ingress" {
    for_each = var.strict_nacl ? [] : [1]
    content {
      protocol   = -1
      rule_no    = 100
      action     = "allow"
      cidr_block = var.vpc_cidr
      from_port  = 0
      to_port    = 0
    }
  }

  dynamic "ingress" {
    for_each = var.strict_nacl ? [] : [1]
    content {
      protocol        = -1
      rule_no         = 101
      action          = "allow"
      ipv6_cidr_block = aws_vpc.this.ipv6_cidr_block
      from_port       = 0
      to_port         = 0
    }
  }

  dynamic "ingress" {
    for_each = var.strict_nacl ? [] : [1]
    content {
      protocol   = "tcp"
      rule_no    = 200
      action     = "allow"
      cidr_block = "0.0.0.0/0"
      from_port  = 1024
      to_port    = 65535
    }
  }

  dynamic "ingress" {
    for_each = var.strict_nacl ? [] : [1]
    content {
      protocol        = "tcp"
      rule_no         = 201
      action          = "allow"
      ipv6_cidr_block = "::/0"
      from_port       = 1024
      to_port         = 65535
    }
  }

  tags = {
    Name = "${var.project}-nacl"
  }
}
