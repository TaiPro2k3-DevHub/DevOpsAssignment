locals {
  ssm_db_params = var.enable_lambda ? {
    host     = { value = aws_db_proxy.this.endpoint, type = "String" }
    port     = { value = tostring(aws_db_instance.postgres.port), type = "String" }
    name     = { value = var.db_name, type = "String" }
    user     = { value = var.db_username, type = "String" }
    password = { value = var.db_password, type = "SecureString" }
  } : {}
}

resource "aws_ecr_repository" "lambda" {
  count = var.enable_lambda ? 1 : 0

  name                 = "${var.project}-api-lambda"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = false
  }
}

resource "aws_security_group" "lambda" {
  count = var.enable_lambda ? 1 : 0

  name        = "${var.project}-lambda-sg"
  description = "Security group for Lambda API in private subnets"
  vpc_id      = aws_vpc.this.id

  tags = {
    Name = "${var.project}-lambda-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "lambda_ipv4" {
  count = var.enable_lambda ? 1 : 0

  security_group_id = aws_security_group.lambda[0].id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "lambda_ipv6" {
  count = var.enable_lambda ? 1 : 0

  security_group_id = aws_security_group.lambda[0].id
  ip_protocol       = "-1"
  cidr_ipv6         = "::/0"
}

resource "aws_vpc_security_group_ingress_rule" "rds_proxy_from_lambda" {
  count = var.enable_lambda ? 1 : 0

  security_group_id            = aws_security_group.rds_proxy.id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.lambda[0].id
}

resource "aws_ssm_parameter" "db" {
  for_each = local.ssm_db_params

  name      = "/${var.project}/db/${each.key}"
  type      = each.value.type
  value     = each.value.value
  overwrite = true
}

resource "aws_iam_role" "lambda" {
  count = var.enable_lambda ? 1 : 0

  name = "${var.project}-api-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_vpc_exec" {
  count = var.enable_lambda ? 1 : 0

  role       = aws_iam_role.lambda[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "lambda_ssm_read" {
  count = var.enable_lambda ? 1 : 0

  name = "${var.project}-lambda-ssm-read"
  role = aws_iam_role.lambda[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ssm:GetParameter",
        "ssm:GetParameters",
        "ssm:GetParametersByPath",
      ]
      Resource = "arn:aws:ssm:${var.aws_region}:*:parameter/${var.project}/db/*"
    }]
  })
}

resource "aws_lambda_function" "api" {
  count = var.enable_lambda ? 1 : 0

  function_name = "${var.project}-api-lambda"
  role          = aws_iam_role.lambda[0].arn
  package_type  = "Image"
  image_uri     = var.lambda_image_uri != "" ? var.lambda_image_uri : "${aws_ecr_repository.lambda[0].repository_url}:latest"
  architectures = [var.lambda_architecture]
  memory_size   = 1024
  timeout       = 15
  publish       = true

  vpc_config {
    subnet_ids = [
      aws_subnet.this["private-subnet-1"].id,
      aws_subnet.this["private-subnet-2"].id,
    ]
    security_group_ids          = [aws_security_group.lambda[0].id]
    ipv6_allowed_for_dual_stack = true
  }

  environment {
    variables = {
      USE_SSM          = "true"
      SSM_PREFIX       = "/${var.project}/db"
      AWS_SSM_ENDPOINT = "https://ssm.${var.aws_region}.api.aws"
      DB_HOST          = aws_db_proxy.this.endpoint
      DB_PORT          = tostring(aws_db_instance.postgres.port)
      DB_NAME          = var.db_name
      DB_USER          = var.db_username
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.lambda_vpc_exec,
    aws_iam_role_policy.lambda_ssm_read,
  ]
}

resource "aws_lambda_alias" "prod" {
  count = var.enable_lambda ? 1 : 0

  name             = "prod"
  function_name    = aws_lambda_function.api[0].function_name
  function_version = aws_lambda_function.api[0].version
}

resource "aws_lambda_provisioned_concurrency_config" "prod" {
  count = var.enable_lambda && var.lambda_provisioned_concurrency > 0 ? 1 : 0

  function_name                     = aws_lambda_function.api[0].function_name
  qualifier                         = aws_lambda_alias.prod[0].name
  provisioned_concurrent_executions = var.lambda_provisioned_concurrency
}

resource "aws_apigatewayv2_api" "http" {
  count = var.enable_lambda ? 1 : 0

  name          = "${var.project}-http-api"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "lambda" {
  count = var.enable_lambda ? 1 : 0

  api_id                 = aws_apigatewayv2_api.http[0].id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_alias.prod[0].invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "default" {
  count = var.enable_lambda ? 1 : 0

  api_id    = aws_apigatewayv2_api.http[0].id
  route_key = "$default"
  target    = "integrations/${aws_apigatewayv2_integration.lambda[0].id}"
}

resource "aws_apigatewayv2_stage" "default" {
  count = var.enable_lambda ? 1 : 0

  api_id      = aws_apigatewayv2_api.http[0].id
  name        = "$default"
  auto_deploy = true
}

resource "aws_lambda_permission" "apigw" {
  count = var.enable_lambda ? 1 : 0

  statement_id  = "AllowExecutionFromAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api[0].function_name
  qualifier     = aws_lambda_alias.prod[0].name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http[0].execution_arn}/*/*"
}
