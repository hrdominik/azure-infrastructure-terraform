locals {
  common_tags = merge(
    {
      "Environment"        = var.environment
      "Function"           = "Shared Container Registry"
      "Service"            = "foundation"
      "Owner(technical)"   = var.owner
      "Owner(operational)" = var.owner
      "ManagedBy"          = "Terraform"
    },
    var.extra_tags
  )
}