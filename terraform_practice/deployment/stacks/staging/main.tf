module "network" {
  source = "../../modules/network"

  stage      = var.stage
  cidr_block = var.cidr_block
}
