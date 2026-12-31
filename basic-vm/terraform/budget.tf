# ------------------------------------------------------------------------------
# Monthly Azure Consumption Budget (Resource Group Scope)
# ------------------------------------------------------------------------------

resource "azurerm_consumption_budget_resource_group" "this" {
  count = var.enable_budget ? 1 : 0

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
      condition     = var.budget_start_date != null
      error_message = "Set budget_start_date (YYYY-MM-01T00:00:00Z) when enable_budget is true."
    }

    precondition {
      condition     = length(var.budget_notification_emails) > 0
      error_message = "Provide at least one email address in budget_notification_emails when enable_budget is true."
    }
  }
}
