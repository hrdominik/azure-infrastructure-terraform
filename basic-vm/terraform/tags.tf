locals {
  common_tags = merge(
    {
      "Environment"        = var.environment
      "Function"           = "Web Hosting"
      "Service"            = var.project_name
      "Owner(technical)"   = var.owner
      "Owner(operational)" = var.owner
      "ManagedBy"          = "Terraform"
    },
    var.extra_tags
  )
}