locals {
  common_tags = merge(
    {
      "Environment"        = var.environment
      "Function"           = "Platform / IaC"
      "Service"            = "Terraform Remote State"
      "Owner(technical)"   = var.owner
      "Owner(operational)" = var.owner
      "ManagedBy"          = "Terraform"
    },
    var.extra_tags
  )
}
