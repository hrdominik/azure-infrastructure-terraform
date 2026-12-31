locals {
  common_tags = merge(
    {
      "Environment"      = var.environment
      "Function"         = var.workload_function
      "Service"          = coalesce(var.service_name, "app-service")
      "OwnerTechnical"   = var.owner
      "OwnerOperational" = var.owner
      "ManagedBy"        = "Terraform"
    },
    var.extra_tags
  )
}
