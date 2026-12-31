locals {
  # Derived resource names and fixed platform constants belong here;
  # deployment inputs and optional overrides belong in variables.tf.
  name_component = upper(replace(var.name_component, "-", ""))

  resource_group_name = coalesce(var.resource_group_name, "VSEDHRRG${local.name_component}001")
  vnet_name           = "VSEDHRVNET${local.name_component}001"
  subnet_name         = "VSEDHRSNET${local.name_component}001"
  nsg_name            = "VSEDHRNSG${local.name_component}001"
  nsg_rule_ssh_name   = "VSEDHRNSR${local.name_component}SSH001"
  nsg_rule_http_name  = "VSEDHRNSR${local.name_component}HTTP001"
  nsg_rule_https_name = "VSEDHRNSR${local.name_component}HTTPS001"
  nsg_rule_app_name   = "VSEDHRNSR${local.name_component}APP001"
  public_ip_name      = "VSEDHRPIP${local.name_component}001"
  nic_name            = "VSEDHRNIC${local.name_component}001"
  nic_ip_config_name  = "VSEDHRIPC${local.name_component}001"
  vm_name             = "VSEDHRVM${local.name_component}001"
  os_disk_name        = "VSEDHRDSK${local.name_component}OS001"
  budget_name         = "VSEDHRBUD${local.name_component}001"

  # Fixed Azure platform constants (Basic Public IP SKU is retired; Standard requires Static)
  public_ip_sku               = "Standard"
  public_ip_allocation_method = "Static"
  nic_private_ip_allocation   = "Dynamic"
  os_disk_caching             = "ReadWrite"

  acr_login_server = var.enable_acr ? data.terraform_remote_state.foundation[0].outputs.acr_login_server : ""
}
