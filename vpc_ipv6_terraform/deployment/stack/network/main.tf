# Đặt tên VPC là vpc_f8 
# Cấu hình cho VPC này hỗ trợ IPv4 và IPv6 
resource "aws_vpc" "vpc" {
  cidr_block = "10.0.0.0/16"

  # instance_tenancy: Để single tenant hay share tenant. 
  instance_tenancy                 = "default"
  assign_generated_ipv6_cidr_block = true

  # Cái này sẽ dùng để hiển thị trên AWS Console, còn vpc_f8 ở resource là khai báo định danh nội bộ trong code terraform thôi
  tags = {
    Name = "vpc_${var.stage}"
  }
}

resource "aws_internet_gateway" "internet_gateway" {
  vpc_id = aws_vpc.vpc.id

  tags = {
    Name = "internet_gateway_${var.stage}"
  }
}

resource "aws_egress_only_internet_gateway" "egress_only_internet_gateway" {
  vpc_id = aws_vpc.vpc.id

  tags = {
    Name = "egress_only_internet_gateway_${var.stage}"
  }
}

resource "aws_route_table" "private_route_table" {
  vpc_id = aws_vpc.vpc.id

  tags = {
    Name = "private_route_table_${var.stage}"
  }
}

resource "aws_route_table" "public_route_table" {
  vpc_id = aws_vpc.vpc.id

  route {
    # Cho phép toàn bộ traffic từ public subnet đi ra Internet
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.internet_gateway.id
  }

  tags = {
    Name = "public_route_table_${var.stage}"
  }
}

# Chia subnet
resource "aws_subnet" "private_subnet_a" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = "10.0.0.0/18"
  availability_zone = var.availability_zone_a

  ipv6_cidr_block                 = cidrsubnet(aws_vpc.vpc.ipv6_cidr_block, 8, 0)
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "private_subnet_a_${var.stage}"
  }
}

resource "aws_subnet" "private_subnet_b" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = "10.0.64.0/18"
  availability_zone = var.availability_zone_b

  ipv6_cidr_block                 = cidrsubnet(aws_vpc.vpc.ipv6_cidr_block, 8, 1)
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "private_subnet_b_${var.stage}"
  }
}

resource "aws_subnet" "public_subnet_a" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = "10.0.128.0/18"
  availability_zone = var.availability_zone_a

  ipv6_cidr_block                 = cidrsubnet(aws_vpc.vpc.ipv6_cidr_block, 8, 2)
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "public_subnet_a_${var.stage}"
  }
}

resource "aws_subnet" "public_subnet_b" {
  vpc_id            = aws_vpc.vpc.id
  cidr_block        = "10.0.192.0/18"
  availability_zone = var.availability_zone_b

  ipv6_cidr_block                 = cidrsubnet(aws_vpc.vpc.ipv6_cidr_block, 8, 3)
  assign_ipv6_address_on_creation = true

  tags = {
    Name = "public_subnet_b_${var.stage}"
  }
}

# 1. Gắn các Public Subnet vào Public Route Table (để ra được Internet)
resource "aws_route_table_association" "public_subnet_a_association" {
  subnet_id      = aws_subnet.public_subnet_a.id
  route_table_id = aws_route_table.public_route_table.id
}
resource "aws_route_table_association" "public_subnet_b_association" {
  subnet_id      = aws_subnet.public_subnet_b.id
  route_table_id = aws_route_table.public_route_table.id
}
# 2. Gắn các Private Subnet vào Private Route Table
resource "aws_route_table_association" "private_subnet_a_association" {
  subnet_id      = aws_subnet.private_subnet_a.id
  route_table_id = aws_route_table.private_route_table.id
}
resource "aws_route_table_association" "private_subnet_b_association" {
  subnet_id      = aws_subnet.private_subnet_b.id
  route_table_id = aws_route_table.private_route_table.id
}