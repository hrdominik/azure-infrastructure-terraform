locals {
  common_tags = merge(
    {
      "Environment"        = var.environment
      "Function"           = var.workload_function
      "Service"            = coalesce(var.service_name, "Terraform Remote State")
      "Owner(technical)"   = var.owner
      "Owner(operational)" = var.owner
      "ManagedBy"          = "Terraform"
    },
    var.extra_tags
  )
}
