locals {
  # Derived resource names and fixed platform/app constants belong here;
  # deployment inputs and optional overrides belong in variables.tf.
  name_prefix           = upper(replace(var.name_prefix, "-", ""))
  name_component        = upper(replace(var.name_component, "-", ""))
  app_location          = coalesce(var.app_location, var.location)
  use_separate_app_vnet = lower(local.app_location) != lower(var.location)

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
    "${lower(local.name_prefix)}${lower(local.name_component)}.private.postgres.database.azure.com"
  )
  private_dns_zone_link_name = "${local.name_prefix}PDNSLNK${local.name_component}001"
  budget_name                = "${local.name_prefix}BUD${local.name_component}001"
  database_lock_name         = "${local.name_prefix}LCK${local.name_component}DB001"

  app_vnet_name                  = "${local.name_prefix}VNET${local.name_component}WEB001"
  app_to_db_peering_name         = "${local.name_prefix}PEER${local.name_component}WEB2DB001"
  db_to_app_peering_name         = "${local.name_prefix}PEER${local.name_component}DB2WEB001"
  app_private_dns_zone_link_name = "${local.name_prefix}PDNSLNK${local.name_component}WEB001"
  app_service_subnet_name        = "${local.name_prefix}SNET${local.name_component}WEB001"
  service_plan_name              = "${local.name_prefix}ASP${local.name_component}001"
  app_service_name = coalesce(
    var.app_service_name,
    lower("${local.name_prefix}WEB${local.name_component}001")
  )

  # Fixed Azure networking and delegation constants
  app_service_subnet_delegation_name         = "app-service"
  app_service_subnet_service_delegation_name = "Microsoft.Web/serverFarms"
  app_service_subnet_delegation_actions      = ["Microsoft.Network/virtualNetworks/subnets/action"]
  db_subnet_delegation_name                  = "postgresql-flexible-server"
  db_subnet_service_delegation_name          = "Microsoft.DBforPostgreSQL/flexibleServers"
  db_subnet_delegation_actions               = ["Microsoft.Network/virtualNetworks/subnets/join/action"]
  postgresql_subnet_service_endpoints        = ["Microsoft.Storage"]

  # Fixed architecture and security constants
  postgresql_password_length = 32
  app_cookie_secure          = true

  database_url = "postgresql+asyncpg://${var.postgresql_administrator_login}:${urlencode(random_password.database.result)}@${azurerm_postgresql_flexible_server.this.fqdn}:5432/${var.database_name}?ssl=require"
}
