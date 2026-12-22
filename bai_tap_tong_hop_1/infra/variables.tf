variable "aws_region" {
  description = "AWS region to deploy resources into"
  type        = string
  default     = "ap-southeast-2"
}

variable "aws_profile" {
  description = "Optional AWS CLI profile name (null uses default environment/profile)"
  type        = string
  default     = null
}

variable "project" {
  description = "Prefix used for naming resources"
  type        = string
  default     = "f8"
}

variable "vpc_cidr" {
  description = "IPv4 CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "strict_nacl" {
  description = "true: block all inbound traffic (Bai 1); false: also allow VPC CIDR & ephemeral ports for Lambda/RDS return traffic (Bai 3)"
  type        = bool
  default     = true
}

variable "postgres_version" {
  description = "PostgreSQL major/minor version supported in the target region"
  type        = string
  default     = "18.3"
}

variable "db_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "f8db"
}

variable "db_username" {
  description = "Master username for RDS PostgreSQL"
  type        = string
  default     = "postgres"
}

variable "db_password" {
  description = "Master password for RDS PostgreSQL (pass via TF_VAR_db_password or prompt)"
  type        = string
  sensitive   = true
}

variable "enable_lambda" {
  description = "Set true once the Lambda container image is pushed to ECR (Bai 3)"
  type        = bool
  default     = false
}

variable "lambda_image_uri" {
  description = "ECR image URI for the Lambda container (empty uses the created ECR repo :latest)"
  type        = string
  default     = ""
}

variable "lambda_architecture" {
  description = "Lambda CPU architecture (arm64 or x86_64)"
  type        = string
  default     = "arm64"
}

variable "lambda_provisioned_concurrency" {
  description = "Number of warm Lambda instances (20 per assignment; set 0 when idle to avoid charges)"
  type        = number
  default     = 20
}
