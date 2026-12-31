locals {
  name_component = "APP"

  resource_group_name = coalesce(var.resource_group_name, "VSEDHRRG${local.name_component}001")
  vnet_name           = "VSEDHRVNET${local.name_component}001"
  aca_subnet_name     = "VSEDHRSNET${local.name_component}ACA001"
  db_subnet_name      = "VSEDHRSNET${local.name_component}DB001"
  environment_name    = "vsedhr-ctt-env-001"
  app_name            = "vsedhr-ctt-collaboration-001"
  identity_name       = "VSEDHRID${local.name_component}ACR001"
  database_server_name = coalesce(
    var.postgresql_server_name,
    "vsedhr-pg-ctt-001"
  )
  private_dns_zone_name      = "vsedhrctt.private.postgres.database.azure.com"
  private_dns_zone_link_name = "VSEDHRPDNSLNK${local.name_component}001"
  budget_name                = "VSEDHRBUD${local.name_component}001"
  database_name              = var.database_name
  database_lock_name         = "VSEDHRLCK${local.name_component}DB001"

  aca_subnet_delegation_name         = "container-apps"
  aca_subnet_service_delegation_name = "Microsoft.App/environments"
  db_subnet_delegation_name          = "postgresql-flexible-server"
  db_subnet_service_delegation_name  = "Microsoft.DBforPostgreSQL/flexibleServers"
  http_scale_rule_name               = "http"
  container_name                     = "ctt-collaboration"
  database_url_secret_name           = "database-url"
  app_secret_key_secret_name         = "app-secret-key"
  admin_password_hash_secret_name    = "admin-password-hash"

  workload_profile_name = var.container_app_workload_profile_type

  postgresql_subnet_service_endpoints = ["Microsoft.Storage"]
  aca_subnet_delegation_actions       = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
  db_subnet_delegation_actions        = ["Microsoft.Network/virtualNetworks/subnets/join/action"]


  application_environment_names = {
    database_url            = "DATABASE_URL"
    secret_key              = "SECRET_KEY"
    admin_username          = "ADMIN_USERNAME"
    admin_password_hash     = "ADMIN_PASSWORD_HASH"
    cookie_secure           = "COOKIE_SECURE"
    rate_limit_max_attempts = "RATE_LIMIT_MAX_ATTEMPTS"
    rate_limit_window       = "RATE_LIMIT_WINDOW_SECONDS"
    static_directory        = "STATIC_DIR"
  }

  database_url = "postgresql+asyncpg://${var.postgresql_administrator_login}:${urlencode(random_password.database.result)}@${azurerm_postgresql_flexible_server.this.fqdn}:5432/${local.database_name}?ssl=require"
}
