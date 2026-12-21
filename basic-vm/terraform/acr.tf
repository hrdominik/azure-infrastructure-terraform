# ------------------------------------------------------------------------------
# Azure Container Registry (Optional, Basic SKU for minimal cost)
# ------------------------------------------------------------------------------

resource "azurerm_container_registry" "this" {
  count = var.enable_acr ? 1 : 0

  name                = var.acr_name
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = var.acr_sku
  admin_enabled       = var.acr_admin_enabled
  tags                = merge(local.common_tags, { "Component" = "Registry" })

  lifecycle {
    precondition {
      condition     = var.acr_name != null && var.acr_name != ""
      error_message = "acr_name must be set when enable_acr is true (5-50 lowercase alphanumeric characters)."
    }
  }
}

# Grant the VM's SystemAssigned Managed Identity pull access to ACR (no static credentials)
resource "azurerm_role_assignment" "vm_acr_pull" {
  count = var.enable_acr ? 1 : 0

  scope                = azurerm_container_registry.this[0].id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_linux_virtual_machine.this.identity[0].principal_id
}
