data "terraform_remote_state" "foundation" {
  count   = var.enable_acr ? 1 : 0
  backend = "azurerm"

  config = {
    resource_group_name  = var.foundation_state_resource_group_name
    storage_account_name = var.foundation_state_storage_account_name
    container_name       = var.foundation_state_container_name
    key                  = var.foundation_state_key
    use_azuread_auth     = true
  }
}

resource "azurerm_role_assignment" "vm_acr_pull" {
  count = var.enable_acr ? 1 : 0

  scope                            = data.terraform_remote_state.foundation[0].outputs.acr_id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_linux_virtual_machine.this.identity[0].principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}