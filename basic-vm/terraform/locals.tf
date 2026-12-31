locals {
  # Derived resource names and fixed platform constants belong here;
  # deployment inputs and optional overrides belong in variables.tf.
  name_prefix    = upper(replace(var.name_prefix, "-", ""))
  name_component = upper(replace(var.name_component, "-", ""))

  resource_group_name = coalesce(var.resource_group_name, "${local.name_prefix}RG${local.name_component}001")
  vnet_name           = "${local.name_prefix}VNET${local.name_component}001"
  subnet_name         = "${local.name_prefix}SNET${local.name_component}001"
  nsg_name            = "${local.name_prefix}NSG${local.name_component}001"
  nsg_rule_ssh_name   = "${local.name_prefix}NSR${local.name_component}SSH001"
  nsg_rule_http_name  = "${local.name_prefix}NSR${local.name_component}HTTP001"
  nsg_rule_https_name = "${local.name_prefix}NSR${local.name_component}HTTPS001"
  nsg_rule_app_name   = "${local.name_prefix}NSR${local.name_component}APP001"
  public_ip_name      = "${local.name_prefix}PIP${local.name_component}001"
  nic_name            = "${local.name_prefix}NIC${local.name_component}001"
  nic_ip_config_name  = "${local.name_prefix}IPC${local.name_component}001"
  vm_name             = "${local.name_prefix}VM${local.name_component}001"
  os_disk_name        = "${local.name_prefix}DSK${local.name_component}OS001"
  budget_name         = "${local.name_prefix}BUD${local.name_component}001"

  # Fixed Azure platform constants (Basic Public IP SKU is retired; Standard requires Static)
  public_ip_sku               = "Standard"
  public_ip_allocation_method = "Static"
  nic_private_ip_allocation   = "Dynamic"
  os_disk_caching             = "ReadWrite"

  acr_login_server = var.enable_acr ? data.terraform_remote_state.foundation[0].outputs.acr_login_server : ""
}
