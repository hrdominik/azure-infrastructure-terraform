locals {
  resource_component_tags = {
    core        = "Core"
    networking  = "Networking"
    database    = "Database"
    identity    = "Identity"
    compute     = "Compute"
    application = "Application"
  }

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