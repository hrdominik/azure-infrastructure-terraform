locals {
  # Derived resource names and fixed platform/app constants belong here;
  # deployment inputs and optional overrides belong in variables.tf.
  name_prefix    = upper(replace(var.name_prefix, "-", ""))
  name_component = upper(replace(var.name_component, "-", ""))

  resource_group_name = coalesce(var.resource_group_name, "${local.name_prefix}RG${local.name_component}001")
  vnet_name           = "${local.name_prefix}VNET${local.name_component}001"
  db_subnet_name      = "${local.name_prefix}SNET${local.name_component}DB001"
  identity_name       = "${local.name_prefix}ID${local.name_component}ACR001"
  database_server_name = coalesce(
    var.postgresql_server_name,
    lower("${local.name_prefix}PSQL${local.name_component}001")
  )
  private_dns_zone_name = coalesce(
    var.postgresql_private_dns_zone_name,
    "${local.name_prefix}${lower(local.name_component)}.private.postgres.database.azure.com"
  )
  private_dns_zone_link_name = "${local.name_prefix}PDNSLNK${local.name_component}001"
  budget_name                = "${local.name_prefix}BUD${local.name_component}001"
  database_lock_name         = "${local.name_prefix}LCK${local.name_component}DB001"

  aca_subnet_name  = "${local.name_prefix}SNET${local.name_component}ACA001"
  environment_name = lower("${local.name_prefix}CAE${local.name_component}001")
  app_name         = lower("${local.name_prefix}CA${local.name_component}001")
  infrastructure_resource_group_name = coalesce(
    var.infrastructure_resource_group_name,
    "${local.resource_group_name}ENV001"
  )

  # Fixed Azure networking and delegation constants
  aca_subnet_delegation_name          = "container-apps"
  aca_subnet_service_delegation_name  = "Microsoft.App/environments"
  aca_subnet_delegation_actions       = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
  db_subnet_delegation_name           = "postgresql-flexible-server"
  db_subnet_service_delegation_name   = "Microsoft.DBforPostgreSQL/flexibleServers"
  db_subnet_delegation_actions        = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
  postgresql_subnet_service_endpoints = ["Microsoft.Storage"]

  # Fixed architecture and bootstrap constants
  postgresql_password_length                 = 32
  workload_profile_type                      = "Consumption"
  environment_internal_load_balancer_enabled = false
  environment_zone_redundancy_enabled        = false
  app_revision_mode                          = "Single"
  app_initial_image                          = "mcr.microsoft.com/k8se/quickstart:latest"
  app_initial_ingress = {
    external_enabled           = false
    allow_insecure_connections = false
    target_port                = 80
    transport                  = "auto"
  }

  # Internal Container Apps identifiers and fixed app settings
  http_scale_rule_name            = "http"
  container_name                  = "ctt-collaboration"
  database_url_secret_name        = "database-url"
  app_secret_key_secret_name      = "app-secret-key"
  admin_password_hash_secret_name = "admin-password-hash"
  app_cookie_secure               = true
  app_static_directory            = "/app/static"

  database_url = "postgresql+asyncpg://${var.postgresql_administrator_login}:${urlencode(random_password.database.result)}@${azurerm_postgresql_flexible_server.this.fqdn}:5432/${var.database_name}?ssl=require"
}
