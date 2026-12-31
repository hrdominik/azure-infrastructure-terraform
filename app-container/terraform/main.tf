data "azurerm_client_config" "current" {}

data "terraform_remote_state" "foundation" {
  backend = "azurerm"

  config = {
    resource_group_name  = var.state_resource_group_name
    storage_account_name = var.state_storage_account_name
    container_name       = var.foundation_state_container_name
    key                  = var.foundation_state_key
    use_azuread_auth     = true
  }
}

resource "azurerm_resource_group" "this" {
  name     = local.resource_group_name
  location = var.location
  tags     = local.common_tags
}

resource "azurerm_virtual_network" "this" {
  name                = local.vnet_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = var.vnet_address_space
  tags                = merge(local.common_tags, { "Component" = "Networking" })
}

resource "azurerm_subnet" "aca" {
  name                 = local.aca_subnet_name
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = var.aca_subnet_address_prefixes

  delegation {
    name = local.aca_subnet_delegation_name

    service_delegation {
      name    = local.aca_subnet_service_delegation_name
      actions = local.aca_subnet_delegation_actions
    }
  }
}

resource "azurerm_subnet" "database" {
  name                 = local.db_subnet_name
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = var.db_subnet_address_prefixes
  service_endpoints    = local.postgresql_subnet_service_endpoints

  delegation {
    name = local.db_subnet_delegation_name

    service_delegation {
      name    = local.db_subnet_service_delegation_name
      actions = local.db_subnet_delegation_actions
    }
  }
}

resource "azurerm_private_dns_zone" "database" {
  name                = local.private_dns_zone_name
  resource_group_name = azurerm_resource_group.this.name
  tags                = merge(local.common_tags, { "Component" = "Networking" })
}

resource "azurerm_private_dns_zone_virtual_network_link" "database" {
  name                  = local.private_dns_zone_link_name
  private_dns_zone_name = azurerm_private_dns_zone.database.name
  resource_group_name   = azurerm_resource_group.this.name
  virtual_network_id    = azurerm_virtual_network.this.id
  registration_enabled  = false
  tags                  = merge(local.common_tags, { "Component" = "Networking" })
}

resource "random_password" "database" {
  length      = var.postgresql_password_length
  lower       = true
  upper       = true
  numeric     = true
  special     = false
  min_lower   = 1
  min_upper   = 1
  min_numeric = 1
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                          = local.database_server_name
  resource_group_name           = azurerm_resource_group.this.name
  location                      = azurerm_resource_group.this.location
  version                       = var.postgresql_version
  administrator_login           = var.postgresql_administrator_login
  administrator_password        = random_password.database.result
  sku_name                      = var.postgresql_sku_name
  storage_mb                    = var.postgresql_storage_mb
  storage_tier                  = var.postgresql_storage_tier
  backup_retention_days         = var.backup_retention_days
  geo_redundant_backup_enabled  = var.postgresql_geo_redundant_backup_enabled
  auto_grow_enabled             = var.postgresql_auto_grow_enabled
  public_network_access_enabled = false
  delegated_subnet_id           = azurerm_subnet.database.id
  private_dns_zone_id           = azurerm_private_dns_zone.database.id
  tags                          = merge(local.common_tags, { "Component" = "Database" })

  depends_on = [azurerm_private_dns_zone_virtual_network_link.database]

  lifecycle {
    ignore_changes = [zone]
  }
}

resource "azurerm_postgresql_flexible_server_database" "this" {
  name      = local.database_name
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}

resource "azurerm_management_lock" "database" {
  name       = local.database_lock_name
  scope      = azurerm_postgresql_flexible_server.this.id
  lock_level = "CanNotDelete"
  notes      = "Protect the PostgreSQL server from accidental Azure deletion. Terraform destroy can remove this managed lock."
}

resource "azurerm_user_assigned_identity" "acr_pull" {
  name                = local.identity_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = merge(local.common_tags, { "Component" = "Identity" })
}

resource "azurerm_role_assignment" "acr_pull" {
  scope                            = data.terraform_remote_state.foundation.outputs.acr_id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_user_assigned_identity.acr_pull.principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

resource "azurerm_container_app_environment" "this" {
  name                               = local.environment_name
  location                           = azurerm_resource_group.this.location
  resource_group_name                = azurerm_resource_group.this.name
  infrastructure_resource_group_name = var.infrastructure_resource_group_name
  infrastructure_subnet_id           = azurerm_subnet.aca.id
  internal_load_balancer_enabled     = var.container_app_environment_internal_load_balancer_enabled
  zone_redundancy_enabled            = var.container_app_zone_redundancy_enabled

  workload_profile {
    name                  = local.workload_profile_name
    workload_profile_type = var.container_app_workload_profile_type
  }

  tags = merge(local.common_tags, { "Component" = "Compute" })
}

resource "azurerm_container_app" "this" {
  name                         = local.app_name
  resource_group_name          = azurerm_resource_group.this.name
  container_app_environment_id = azurerm_container_app_environment.this.id
  revision_mode                = var.container_app_revision_mode
  workload_profile_name        = local.workload_profile_name
  tags                         = merge(local.common_tags, { "Component" = "Application" })

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.acr_pull.id]
  }

  registry {
    server   = data.terraform_remote_state.foundation.outputs.acr_login_server
    identity = azurerm_user_assigned_identity.acr_pull.id
  }

  secret {
    name  = local.database_url_secret_name
    value = local.database_url
  }

  secret {
    name  = local.app_secret_key_secret_name
    value = var.app_secret_key
  }

  secret {
    name  = local.admin_password_hash_secret_name
    value = var.admin_password_hash
  }

  template {
    min_replicas               = var.container_app_min_replicas
    max_replicas               = var.container_app_max_replicas
    cooldown_period_in_seconds = var.container_app_cooldown_seconds

    http_scale_rule {
      name                = local.http_scale_rule_name
      concurrent_requests = var.container_app_http_concurrent_requests
    }

    container {
      name   = local.container_name
      image  = var.container_app_initial_image
      cpu    = var.container_cpu
      memory = var.container_memory

      env {
        name        = local.application_environment_names.database_url
        secret_name = local.database_url_secret_name
      }

      env {
        name        = local.application_environment_names.secret_key
        secret_name = local.app_secret_key_secret_name
      }

      env {
        name        = local.application_environment_names.admin_password_hash
        secret_name = local.admin_password_hash_secret_name
      }

      env {
        name  = local.application_environment_names.admin_username
        value = var.app_admin_username
      }

      env {
        name  = local.application_environment_names.cookie_secure
        value = tostring(var.app_cookie_secure)
      }

      env {
        name  = local.application_environment_names.rate_limit_max_attempts
        value = tostring(var.app_rate_limit_max_attempts)
      }

      env {
        name  = local.application_environment_names.rate_limit_window
        value = tostring(var.app_rate_limit_window_seconds)
      }

      env {
        name  = local.application_environment_names.static_directory
        value = var.app_static_directory
      }
    }
  }

  ingress {
    external_enabled           = var.container_app_ingress.external_enabled
    allow_insecure_connections = var.container_app_ingress.allow_insecure_connections
    target_port                = var.container_app_ingress.target_port
    transport                  = var.container_app_ingress.transport

    traffic_weight {
      percentage      = var.container_app_ingress.traffic_weight.percentage
      latest_revision = var.container_app_ingress.traffic_weight.latest_revision
      revision_suffix = var.container_app_ingress.traffic_weight.revision_suffix != "" ? var.container_app_ingress.traffic_weight.revision_suffix : null
    }
  }

  lifecycle {
    ignore_changes = [
      template[0].container[0].image,
      template[0].min_replicas,
      ingress[0].external_enabled,
      ingress[0].target_port,
    ]
  }

  depends_on = [
    azurerm_role_assignment.acr_pull,
    azurerm_postgresql_flexible_server_database.this,
  ]
}

data "azurerm_resources" "infrastructure" {
  name = var.infrastructure_resource_group_name
  type = "Microsoft.Resources/resourceGroups"
}

resource "azurerm_consumption_budget_resource_group" "this" {
  for_each = merge(
    {
      application = azurerm_resource_group.this.id
    },
    {
      for rg in data.azurerm_resources.infrastructure.resources :
      "infrastructure" => rg.id
    }
  )

  name              = local.budget_name
  resource_group_id = each.value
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
}
