data "azurerm_client_config" "current" {}

# ------------------------------------------------------------------------------
# Resource Group
# ------------------------------------------------------------------------------

resource "azurerm_resource_group" "this" {
  name     = local.resource_group_name
  location = var.location
  tags     = merge(local.common_tags, { "Component" = "Core" })
}

# ------------------------------------------------------------------------------
# Storage Account for Terraform Remote State
# ------------------------------------------------------------------------------

resource "azurerm_storage_account" "this" {
  name                             = local.storage_account_name
  resource_group_name              = azurerm_resource_group.this.name
  location                         = azurerm_resource_group.this.location
  account_tier                     = "Standard"
  account_replication_type         = var.account_replication_type
  account_kind                     = "StorageV2"
  min_tls_version                  = "TLS1_2"
  https_traffic_only_enabled       = true
  allow_nested_items_to_be_public  = false
  shared_access_key_enabled        = var.shared_access_key_enabled
  default_to_oauth_authentication  = true
  cross_tenant_replication_enabled = false

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = var.blob_soft_delete_retention_days
    }

    container_delete_retention_policy {
      days = var.container_soft_delete_retention_days
    }
  }

  tags = merge(local.common_tags, { "Component" = "StateStorage" })
}

# resource "azurerm_management_lock" "state_storage" {
#   name       = "${local.name_prefix}LCK${local.name_component}001"
#   scope      = azurerm_storage_account.this.id
#   lock_level = "CanNotDelete"
#   notes      = "Protect the Terraform state Storage Account from accidental deletion."
# }

# ------------------------------------------------------------------------------
# RBAC: Grant current Azure CLI user Storage Blob Data Contributor
# ------------------------------------------------------------------------------

resource "azurerm_role_assignment" "current_user_blob_contributor" {
  count = var.grant_current_user_blob_contributor ? 1 : 0

  scope                = azurerm_storage_account.this.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}

# ------------------------------------------------------------------------------
# One Blob Container per Terraform Project
# ------------------------------------------------------------------------------

resource "azurerm_storage_container" "projects" {
  for_each = toset(var.project_containers)

  name                  = each.value
  storage_account_id    = azurerm_storage_account.this.id
  container_access_type = "private"

  depends_on = [azurerm_role_assignment.current_user_blob_contributor]
}
