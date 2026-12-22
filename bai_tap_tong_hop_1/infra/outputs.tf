output "vpc_id" {
  value = aws_vpc.this.id
}

output "public_subnet_ids" {
  value = [aws_subnet.this["public-1"].id, aws_subnet.this["public-2"].id]
}

output "private_subnet_ids" {
  value = [aws_subnet.this["private-1"].id, aws_subnet.this["private-2"].id]
}

output "rds_endpoint" {
  value = aws_db_instance.postgres.endpoint
}

output "rds_proxy_endpoint" {
  value = aws_db_proxy.this.endpoint
}

output "rds_proxy_security_group_id" {
  value = aws_security_group.rds_proxy.id
}
