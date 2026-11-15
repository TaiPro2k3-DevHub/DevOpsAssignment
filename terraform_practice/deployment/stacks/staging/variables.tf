variable "aws_region" {
  type        = string
  description = "AWS Region"
  default     = "ap-southeast-2"
}

variable "stage" {
  type        = string
  description = "Tên môi trường"
  default     = "staging"
}

variable "cidr_block" {
  type        = string
  description = "Dải CIDR cho VPC môi trường này"
  default     = "10.1.0.0/16"
}
