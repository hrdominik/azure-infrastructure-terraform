locals {
  name_component      = upper(replace(var.project_name, "-", ""))
  resource_group_name = coalesce(var.resource_group_name, "VSEDHRRGP${local.name_component}001")
  vnet_name           = coalesce(var.vnet_name, "VSEDHRVNET${local.name_component}001")
  subnet_name         = coalesce(var.subnet_name, "VSEDHRSNET${local.name_component}001")
  nsg_name            = coalesce(var.nsg_name, "VSEDHRNSG${local.name_component}001")
  public_ip_name      = coalesce(var.public_ip_name, "VSEDHRPIP${local.name_component}001")
  nic_name            = coalesce(var.nic_name, "VSEDHRNIC${local.name_component}001")
  vm_name             = coalesce(var.vm_name, "VSEDHRVM${local.name_component}001")
  budget_name         = coalesce(var.budget_name, "VSEDHRBUD${local.name_component}001")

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

  acr_login_server = var.enable_acr ? azurerm_container_registry.this[0].login_server : ""
}
