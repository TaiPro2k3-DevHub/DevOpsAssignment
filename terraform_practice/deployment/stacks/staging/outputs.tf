output "vpc_id" {
  description = "VPC ID từ module network"
  value       = module.network.vpc_id
}

output "vpc_cidr" {
  description = "CIDR block của VPC"
  value       = module.network.cidr_block
}
