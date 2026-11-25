# terraform hỗ trợ cả AWS, Google Cloud -> cần chỉ định dùng provider nào 
provider "aws" {
  region = var.region
}

# Gọi module network từ file main.tf trong thư mục stack/network
# Lưu ý path này là tương đối so với file main.tf này, vì file này nằm trong thư mục production
module "network" {
  source = "../stack/network"

  #   Override giá trị của biến stage trong module network
  #   Bên trái là các biến truyền vào Module stack, bên phải là các giá trị nạp vào đọc ở file production/variables.tf
  stage               = var.stage
  availability_zone_a = var.availability_zone_a
  availability_zone_b = var.availability_zone_b
}
