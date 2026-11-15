output "vpc_id" {
  description = "ID của VPC được tạo"
  value       = aws_vpc.main.id
}

output "vpc_arn" {
  description = "ARN của VPC"
  value       = aws_vpc.main.arn
}

output "cidr_block" {
  description = "CIDR block của VPC"
  value       = aws_vpc.main.cidr_block
}
