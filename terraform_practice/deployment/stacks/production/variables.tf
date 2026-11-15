variable "aws_region" {
  type        = string
  description = "AWS Region"
  default     = "ap-southeast-2"
}

variable "stage" {
  type        = string
  description = "Tên môi trường"
  default     = "production"
}

variable "cidr_block" {
  type        = string
  description = "Dải CIDR cho VPC môi trường này"
  default     = "10.2.0.0/16"
}
