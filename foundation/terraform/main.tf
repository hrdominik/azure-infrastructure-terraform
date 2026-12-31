resource "azurerm_resource_group" "this" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

data "azurerm_client_config" "current" {}

resource "azurerm_container_registry" "this" {
  name                          = local.acr_name
  resource_group_name           = azurerm_resource_group.this.name
  location                      = azurerm_resource_group.this.location
  sku                           = var.acr_sku
  admin_enabled                 = var.acr_admin_enabled
  public_network_access_enabled = var.acr_public_network_access_enabled
  tags                          = local.common_tags
}

resource "azurerm_role_assignment" "acr_push_operator" {
  scope                = azurerm_container_registry.this.id
  role_definition_name = "AcrPush"
  principal_id         = data.azurerm_client_config.current.object_id
}

# ------------------------------------------------------------------------------
# Monthly Azure Consumption Budget (Resource Group Scope)
# ------------------------------------------------------------------------------

resource "azurerm_consumption_budget_resource_group" "this" {
  name              = local.budget_name
  resource_group_id = azurerm_resource_group.this.id
  amount            = var.budget_amount
  time_grain        = var.budget_time_grain

  time_period {
    start_date = var.budget_start_date
  }

  dynamic "notification" {
    for_each = var.budget_actual_thresholds
    content {
      enabled        = true
      threshold      = notification.value
      operator       = "GreaterThanOrEqualTo"
      threshold_type = "Actual"
      contact_emails = var.budget_notification_emails
    }
  }

  notification {
    enabled        = true
    threshold      = var.budget_forecast_threshold
    operator       = "GreaterThanOrEqualTo"
    threshold_type = "Forecasted"
    contact_emails = var.budget_notification_emails
  }

  lifecycle {
    precondition {
      condition     = length(var.budget_notification_emails) > 0
      error_message = "Provide at least one email address in budget_notification_emails."
    }
  }
}
