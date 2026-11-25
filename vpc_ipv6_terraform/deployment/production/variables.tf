variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "stage" {
  type = string
  default = "production"
}

variable "availability_zone_a" {
  type = string
  default = "ap-southeast-2a"
}

variable "availability_zone_b" {
  type = string
  default = "ap-southeast-2b"
}