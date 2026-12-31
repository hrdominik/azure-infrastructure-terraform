variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

# Note: Visual Studio Enterprise subscriptions frequently restrict PostgreSQL Flexible Server
# B_Standard_B1ms and Container Apps availability to specific regions such as northeurope.
# Adjust or remove this validation if your subscription permits other regions.
variable "location" {
  description = "Azure region for the VNet, Container Apps and PostgreSQL. Pinned to northeurope due to typical Visual Studio Enterprise subscription SKU/quota locks."
  type        = string
  default     = "northeurope"

  validation {
    condition     = lower(var.location) == "northeurope"
    error_message = "This stack is pinned to northeurope for typical Visual Studio Enterprise subscription B1ms/ACA availability. Adjust this validation if your subscription permits other regions."
  }
}

variable "environment" {
  description = "Environment tag value."
  type        = string
  default     = "Personal"
}

variable "owner" {
  description = "Technical and operational owner tag."
  type        = string
  default     = "owner"
}

variable "workload_function" {
  description = "Function tag describing the purpose of the application."
  type        = string
  default     = "Web Application"
}

variable "service_name" {
  description = "Optional Service tag override; null defaults to \"app-container\"."
  type        = string
  default     = null
}

variable "extra_tags" {
  description = "Additional resource tags."
  type        = map(string)
  default     = {}
}

variable "name_prefix" {
  description = "Short subscription/organization prefix used to derive Azure resource names (normalized to uppercase without hyphens)."
  type        = string
  default     = "MYORG"

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+$", var.name_prefix)) && length(replace(var.name_prefix, "-", "")) >= 2 && length(replace(var.name_prefix, "-", "")) <= 12
    error_message = "name_prefix must contain 2-12 alphanumeric characters (hyphens are stripped)."
  }
}

variable "name_component" {
  description = "Short purpose identifier used to derive Azure resource names (normalized to uppercase without hyphens)."
  type        = string
  default     = "APP"

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+$", var.name_component)) && length(replace(var.name_component, "-", "")) >= 2 && length(replace(var.name_component, "-", "")) <= 12
    error_message = "name_component must contain 2-12 alphanumeric characters (hyphens are stripped)."
  }
}

variable "resource_group_name" {
  description = "Optional Resource Group name override; null derives <name_prefix>RG<name_component>001."
  type        = string
  default     = null
}

variable "infrastructure_resource_group_name" {
  description = "Optional Azure-managed infrastructure RG override; null derives <app Resource Group>ENV001. Changing it replaces the environment and app. Do not pre-create this RG."
  type        = string
  default     = null

  validation {
    condition = var.infrastructure_resource_group_name == null ? true : (
      can(regex("^[A-Za-z0-9_().-]{1,90}$", var.infrastructure_resource_group_name)) &&
      !endswith(var.infrastructure_resource_group_name, ".")
    )
    error_message = "Use null or a 1-90 character Resource Group name with letters, numbers, underscores, parentheses, hyphens or periods, without a trailing period."
  }
}

variable "vnet_address_space" {
  description = "Smallest planned address space for the workload VNet."
  type        = list(string)
  default     = ["10.40.0.0/24"]
}

variable "aca_subnet_address_prefixes" {
  description = "Dedicated Container Apps workload-profile subnet; minimum supported size is /27."
  type        = list(string)
  default     = ["10.40.0.0/27"]

  validation {
    condition     = length(var.aca_subnet_address_prefixes) == 1
    error_message = "Provide exactly one Container Apps infrastructure subnet prefix."
  }
}

variable "db_subnet_address_prefixes" {
  description = "Dedicated PostgreSQL delegated subnet; minimum supported size is /28."
  type        = list(string)
  default     = ["10.40.0.32/28"]

  validation {
    condition     = length(var.db_subnet_address_prefixes) == 1
    error_message = "Provide exactly one PostgreSQL delegated subnet prefix."
  }
}

variable "postgresql_server_name" {
  description = "Optional globally unique PostgreSQL server name override; null derives lowercase <name_prefix>psql<name_component>001."
  type        = string
  default     = null

  validation {
    condition     = var.postgresql_server_name == null ? true : can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.postgresql_server_name))
    error_message = "postgresql_server_name must be null or 3-63 lowercase letters, numbers, or hyphens and start/end with a letter or number."
  }
}

variable "postgresql_private_dns_zone_name" {
  description = "Optional Private DNS zone override for PostgreSQL; null derives <name_prefix><name_component>.private.postgres.database.azure.com. Keep unchanged on existing deployments to avoid replacing PostgreSQL."
  type        = string
  default     = null

  validation {
    condition     = var.postgresql_private_dns_zone_name == null ? true : endswith(var.postgresql_private_dns_zone_name, ".private.postgres.database.azure.com")
    error_message = "postgresql_private_dns_zone_name must be null or end with .private.postgres.database.azure.com."
  }
}

variable "postgresql_administrator_login" {
  description = "PostgreSQL server administrator login used by the application connection."
  type        = string
  default     = "pgadmin"

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]{2,62}$", var.postgresql_administrator_login))
    error_message = "postgresql_administrator_login must be 3-63 letters, numbers, or underscores and start with a letter."
  }
}

variable "database_name" {
  description = "Application database name."
  type        = string
  default     = "appdb"
}

variable "postgresql_version" {
  description = "PostgreSQL major version matching the current Compose deployment."
  type        = string
  default     = "17"
}

variable "postgresql_sku_name" {
  description = "Smallest Burstable PostgreSQL SKU requested for this region."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "postgresql_storage_mb" {
  description = "Minimum provisioned Premium SSD capacity (32 GiB). Storage cannot be scaled down in place."
  type        = number
  default     = 32768

  validation {
    condition     = var.postgresql_storage_mb >= 32768
    error_message = "PostgreSQL storage must be at least 32768 MiB (32 GiB)."
  }
}

variable "postgresql_storage_tier" {
  description = "Premium SSD performance tier for the PostgreSQL server."
  type        = string
  default     = "P4"

  validation {
    condition     = contains(["P4", "P6", "P10", "P15", "P20", "P30", "P40", "P50", "P60", "P70", "P80"], var.postgresql_storage_tier)
    error_message = "postgresql_storage_tier must be a supported Premium SSD tier."
  }
}

variable "postgresql_auto_grow_enabled" {
  description = "Allow PostgreSQL storage to grow automatically. Growth cannot be reversed in place."
  type        = bool
  default     = false
}

variable "postgresql_geo_redundant_backup_enabled" {
  description = "Enable geo-redundant PostgreSQL backups."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Minimum supported PostgreSQL backup retention."
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be between 7 and 35."
  }
}

variable "app_secret_key" {
  description = "Production SECRET_KEY; keep it stable across revisions and at least 32 characters long."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.app_secret_key) >= 32
    error_message = "app_secret_key must contain at least 32 characters."
  }
}

variable "admin_password_hash" {
  description = "Argon2id hash for the collaboration admin account."
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^\\$argon2id\\$", var.admin_password_hash))
    error_message = "admin_password_hash must be an Argon2id hash beginning with $argon2id$."
  }
}

variable "container_name" {
  description = "Container name inside the Container App template."
  type        = string
  default     = "app"
}

variable "container_cpu" {
  description = "Minimum Consumption replica CPU allocation."
  type        = number
  default     = 0.25
}

variable "container_memory" {
  description = "Memory allocation matching 0.25 vCPU."
  type        = string
  default     = "0.5Gi"
}

variable "container_app_min_replicas" {
  description = "Minimum number of Container App replicas; zero enables scale-to-zero."
  type        = number
  default     = 0

  validation {
    condition     = var.container_app_min_replicas >= 0
    error_message = "container_app_min_replicas cannot be negative."
  }
}

variable "container_app_max_replicas" {
  description = "Maximum number of Container App replicas."
  type        = number
  default     = 1

  validation {
    condition     = var.container_app_max_replicas >= 1 && var.container_app_max_replicas >= var.container_app_min_replicas && var.container_app_max_replicas <= 300
    error_message = "container_app_max_replicas must be between min_replicas and 300."
  }
}

variable "container_app_cooldown_seconds" {
  description = "Cooldown in seconds before scaling the final replica to zero."
  type        = number
  default     = 1800

  validation {
    condition     = var.container_app_cooldown_seconds >= 0 && floor(var.container_app_cooldown_seconds) == var.container_app_cooldown_seconds
    error_message = "container_app_cooldown_seconds must be a non-negative whole number."
  }
}

variable "container_app_http_concurrent_requests" {
  description = "Concurrent HTTP requests that trigger Container Apps scaling."
  type        = number
  default     = 20

  validation {
    condition     = var.container_app_http_concurrent_requests >= 1
    error_message = "container_app_http_concurrent_requests must be at least 1."
  }
}

variable "app_admin_username" {
  description = "Username for the Collaboration application's admin account."
  type        = string
  default     = "admin"
}

variable "app_rate_limit_max_attempts" {
  description = "Maximum authentication attempts per IP within the rate-limit window."
  type        = number
  default     = 10
}

variable "app_rate_limit_window_seconds" {
  description = "Authentication rate-limit window in seconds."
  type        = number
  default     = 60
}

variable "app_static_directory" {
  description = "Path to bundled frontend assets inside the application container."
  type        = string
  default     = "/app/static"
}

variable "extra_app_settings" {
  description = "Additional non-sensitive environment variables passed to the container."
  type        = map(string)
  default     = {}
}

variable "extra_app_secrets" {
  description = "Additional sensitive environment variables stored as Container Apps secrets and exposed to the container."
  type        = map(string)
  sensitive   = true
  default     = {}
}

variable "budget_amount" {
  description = "Combined budget for the app/DB and managed infrastructure Resource Groups in the subscription billing currency. Notifications only; no spending cap."
  type        = number
  default     = 60
}

variable "budget_time_grain" {
  description = "Azure budget period."
  type        = string
  default     = "Monthly"

  validation {
    condition     = contains(["Monthly", "Quarterly", "Annually"], var.budget_time_grain)
    error_message = "budget_time_grain must be Monthly, Quarterly, or Annually."
  }
}

variable "budget_start_date" {
  description = "Budget start date, first day of the current or a future month in UTC (YYYY-MM-01T00:00:00Z)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "budget_start_date must be the first day of a month in format YYYY-MM-01T00:00:00Z."
  }
}

variable "budget_notification_emails" {
  description = "Recipients for monthly budget notifications."
  type        = list(string)
}

variable "budget_actual_thresholds" {
  description = "Percentage thresholds for actual spend alerts."
  type        = list(number)
  default     = [50, 80, 100]
}

variable "budget_forecast_threshold" {
  description = "Percentage threshold for the forecasted spend alert."
  type        = number
  default     = 100
}

variable "state_storage_account_name" {
  description = "Storage Account hosting the separate Terraform states."
  type        = string
}

variable "state_resource_group_name" {
  description = "Resource Group containing the Terraform state Storage Account."
  type        = string
  default     = "MYORGRGTFS001"
}

variable "foundation_state_container_name" {
  description = "Blob container holding the foundation Terraform state."
  type        = string
  default     = "myorgcntfdn001"
}

variable "foundation_state_key" {
  description = "State blob key used by the foundation stack."
  type        = string
  default     = "foundation.tfstate"
}
