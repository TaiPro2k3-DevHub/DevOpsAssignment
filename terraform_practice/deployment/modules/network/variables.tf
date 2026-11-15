variable "stage" {
  type        = string
  description = "Tên môi trường (development, staging, production)"
}

variable "cidr_block" {
  type        = string
  description = "Dải CIDR block cho VPC"
  default     = "10.0.0.0/16"
}
