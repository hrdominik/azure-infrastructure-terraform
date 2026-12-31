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

resource "azurerm_virtual_network" "app" {
  count = local.use_separate_app_vnet ? 1 : 0

  name                = local.app_vnet_name
  location            = local.app_location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = var.app_vnet_address_space
  tags                = merge(local.common_tags, { "Component" = "Networking" })

  lifecycle {
    precondition {
      condition     = length(setintersection(toset(var.vnet_address_space), toset(var.app_vnet_address_space))) == 0
      error_message = "app_vnet_address_space must not overlap with vnet_address_space when app_location differs from location."
    }
  }
}

resource "azurerm_virtual_network_peering" "app_to_db" {
  count = local.use_separate_app_vnet ? 1 : 0

  name                         = local.app_to_db_peering_name
  resource_group_name          = azurerm_resource_group.this.name
  virtual_network_name         = azurerm_virtual_network.app[0].name
  remote_virtual_network_id    = azurerm_virtual_network.this.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
}

resource "azurerm_virtual_network_peering" "db_to_app" {
  count = local.use_separate_app_vnet ? 1 : 0

  name                         = local.db_to_app_peering_name
  resource_group_name          = azurerm_resource_group.this.name
  virtual_network_name         = azurerm_virtual_network.this.name
  remote_virtual_network_id    = azurerm_virtual_network.app[0].id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = false
  allow_gateway_transit        = false
  use_remote_gateways          = false
}

resource "azurerm_subnet" "app_service" {
  name                 = local.app_service_subnet_name
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = local.use_separate_app_vnet ? azurerm_virtual_network.app[0].name : azurerm_virtual_network.this.name
  address_prefixes     = var.app_service_subnet_address_prefixes

  delegation {
    name = local.app_service_subnet_delegation_name

    service_delegation {
      name    = local.app_service_subnet_service_delegation_name
      actions = local.app_service_subnet_delegation_actions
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

resource "azurerm_private_dns_zone_virtual_network_link" "database_app" {
  count = local.use_separate_app_vnet ? 1 : 0

  name                  = local.app_private_dns_zone_link_name
  private_dns_zone_name = azurerm_private_dns_zone.database.name
  resource_group_name   = azurerm_resource_group.this.name
  virtual_network_id    = azurerm_virtual_network.app[0].id
  registration_enabled  = false
  tags                  = merge(local.common_tags, { "Component" = "Networking" })
}

resource "random_password" "database" {
  length      = local.postgresql_password_length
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
  name      = var.database_name
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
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

resource "azurerm_service_plan" "this" {
  name                = local.service_plan_name
  resource_group_name = azurerm_resource_group.this.name
  location            = local.app_location
  os_type             = "Linux"
  sku_name            = var.app_service_sku_name
  worker_count        = 1
  tags                = merge(local.common_tags, { "Component" = "Compute" })
}

resource "azurerm_linux_web_app" "this" {
  name                                           = local.app_service_name
  resource_group_name                            = azurerm_resource_group.this.name
  location                                       = local.app_location
  service_plan_id                                = azurerm_service_plan.this.id
  virtual_network_subnet_id                      = azurerm_subnet.app_service.id
  https_only                                     = true
  public_network_access_enabled                  = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false
  client_affinity_enabled                        = false
  tags                                           = merge(local.common_tags, { "Component" = "Application" })

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.acr_pull.id]
  }

  site_config {
    always_on                                     = true
    ftps_state                                    = "Disabled"
    minimum_tls_version                           = "1.2"
    scm_minimum_tls_version                       = "1.2"
    http2_enabled                                 = true
    vnet_route_all_enabled                        = false
    container_registry_use_managed_identity       = true
    container_registry_managed_identity_client_id = azurerm_user_assigned_identity.acr_pull.client_id
    health_check_path                             = var.app_health_check_path
    health_check_eviction_time_in_min             = 10

    application_stack {
      docker_image_name   = "${var.container_image_repository}:${var.container_image_tag}"
      docker_registry_url = "https://${data.terraform_remote_state.foundation.outputs.acr_login_server}"
    }
  }

  app_settings = merge(
    {
      DATABASE_URL                        = local.database_url
      SECRET_KEY                          = var.app_secret_key
      ADMIN_USERNAME                      = var.app_admin_username
      ADMIN_PASSWORD_HASH                 = var.admin_password_hash
      COOKIE_SECURE                       = tostring(local.app_cookie_secure)
      RATE_LIMIT_MAX_ATTEMPTS             = tostring(var.app_rate_limit_max_attempts)
      RATE_LIMIT_WINDOW_SECONDS           = tostring(var.app_rate_limit_window_seconds)
      STATIC_DIR                          = var.app_static_directory
      WEBSITES_PORT                       = tostring(var.app_port)
      WEBSITES_ENABLE_APP_SERVICE_STORAGE = "false"
      WEBSITES_CONTAINER_START_TIME_LIMIT = "600"
      WEBSITE_WARMUP_PATH                 = var.app_health_check_path
      WEBSITE_WARMUP_STATUSES             = "200"
    },
    var.extra_app_settings,
    var.extra_app_secrets
  )

  logs {
    http_logs {
      file_system {
        retention_in_days = 3
        retention_in_mb   = 25
      }
    }
  }

  lifecycle {
    # Image releases belong to `make deploy`; all other settings remain in Terraform.
    ignore_changes = [site_config[0].application_stack[0].docker_image_name]
  }

  depends_on = [
    azurerm_role_assignment.acr_pull,
    azurerm_postgresql_flexible_server_database.this,
    azurerm_virtual_network_peering.app_to_db,
    azurerm_virtual_network_peering.db_to_app,
    azurerm_private_dns_zone_virtual_network_link.database_app,
  ]
}

resource "azurerm_management_lock" "database" {
  name       = local.database_lock_name
  scope      = azurerm_postgresql_flexible_server.this.id
  lock_level = "CanNotDelete"
  notes      = "Protect the PostgreSQL server from accidental Azure deletion. Terraform destroy can remove this managed lock."
}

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
}