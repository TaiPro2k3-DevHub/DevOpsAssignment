output "vpc_id" {
  value = aws_vpc.this.id
}

output "public_subnet_ids" {
  value = [aws_subnet.this["public-subnet-1"].id, aws_subnet.this["public-subnet-2"].id]
}

output "private_subnet_ids" {
  value = [aws_subnet.this["private-subnet-1"].id, aws_subnet.this["private-subnet-2"].id]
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

output "ecr_repository_url" {
  value = var.enable_lambda ? aws_ecr_repository.lambda[0].repository_url : null
}

output "lambda_function_name" {
  value = var.enable_lambda ? aws_lambda_function.api[0].function_name : null
}

output "api_gateway_url" {
  value = var.enable_lambda ? aws_apigatewayv2_api.http[0].api_endpoint : null
}
