locals {
  common_tags = merge(
    {
      "Environment"      = var.environment
      "Function"         = var.workload_function
      "Service"          = coalesce(var.service_name, "Terraform Remote State")
      "OwnerTechnical"   = var.owner
      "OwnerOperational" = var.owner
      "ManagedBy"        = "Terraform"
    },
    var.extra_tags
  )
}
