locals {
  common_tags = merge(
    {
      "Environment"        = var.environment
      "Function"           = "Consulting Time Tracker Collaboration"
      "Service"            = "app-container"
      "Owner(technical)"   = var.owner
      "Owner(operational)" = var.owner
      "ManagedBy"          = "Terraform"
    },
    var.extra_tags
  )
}
