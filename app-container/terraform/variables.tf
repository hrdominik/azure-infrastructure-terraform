variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "location" {
  description = "Azure region for the VNet, Container Apps and PostgreSQL."
  type        = string
  default     = "northeurope"

  validation {
    condition     = lower(var.location) == "northeurope"
    error_message = "This stack is pinned to North Europe for B1ms availability."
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
  default     = "dominik.hoehr"
}

variable "extra_tags" {
  description = "Additional resource tags."
  type        = map(string)
  default     = {}
}

variable "resource_group_name" {
  description = "Resource Group name."
  type        = string
  default     = "VSEDHRRGAPPCONTAINER001"
}

variable "infrastructure_resource_group_name" {
  description = "Name Azure assigns to the platform-managed Container Apps infrastructure Resource Group. Changing this replaces the environment and its app. Do not pre-create this Resource Group."
  type        = string
  default     = "VSEDHRRGAPP001ENV001"
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z0-9_().-]{1,90}$", var.infrastructure_resource_group_name)) && !endswith(var.infrastructure_resource_group_name, ".")
    error_message = "Use a 1-90 character Resource Group name with letters, numbers, underscores, parentheses, hyphens or periods, without a trailing period."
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
  description = "Globally unique PostgreSQL Flexible Server name."
  type        = string
  default     = "vsedhr-pg-ctt-001"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.postgresql_server_name))
    error_message = "postgresql_server_name must be 3-63 lowercase letters, numbers, or hyphens and start/end with a letter or number."
  }
}

variable "postgresql_administrator_login" {
  description = "PostgreSQL server administrator login used by the current application connection."
  type        = string
  default     = "cttadmin"

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]{2,62}$", var.postgresql_administrator_login))
    error_message = "postgresql_administrator_login must be 3-63 letters, numbers, or underscores and start with a letter."
  }
}

variable "database_name" {
  description = "Application database name."
  type        = string
  default     = "ctt_collab"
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

variable "postgresql_password_length" {
  description = "Length of the generated PostgreSQL administrator password."
  type        = number
  default     = 32

  validation {
    condition     = var.postgresql_password_length >= 32
    error_message = "postgresql_password_length must be at least 32."
  }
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

variable "container_app_initial_image" {
  description = "Bootstrap image used before the first application image is pushed and deployed."
  type        = string
  default     = "mcr.microsoft.com/k8se/quickstart:latest"
}

variable "container_app_workload_profile_type" {
  description = "Azure Container Apps workload profile type. This stack currently supports Consumption only."
  type        = string
  default     = "Consumption"

  validation {
    condition     = var.container_app_workload_profile_type == "Consumption"
    error_message = "This cost-optimized stack currently supports only the Consumption workload profile."
  }
}

variable "container_app_environment_internal_load_balancer_enabled" {
  description = "Use an internal-only Container Apps environment load balancer."
  type        = bool
  default     = false
}

variable "container_app_ingress" {
  description = "Initial Container App ingress configuration. The deploy target later enables external ingress and changes the target port."
  type = object({
    external_enabled           = bool
    allow_insecure_connections = bool
    target_port                = number
    transport                  = string
    traffic_weight = object({
      percentage      = number
      latest_revision = bool
      revision_suffix = string
    })
  })
  default = {
    external_enabled           = false
    allow_insecure_connections = false
    target_port                = 80
    transport                  = "auto"
    traffic_weight = {
      percentage      = 100
      latest_revision = true
      revision_suffix = ""
    }
  }

  validation {
    condition = (
      var.container_app_ingress.target_port >= 1 &&
      var.container_app_ingress.target_port <= 65535 &&
      contains(["auto", "http", "http2", "tcp"], var.container_app_ingress.transport) &&
      var.container_app_ingress.traffic_weight.percentage == 100 &&
      (var.container_app_ingress.traffic_weight.latest_revision
        ? var.container_app_ingress.traffic_weight.revision_suffix == ""
      : var.container_app_ingress.traffic_weight.revision_suffix != "")
    )
    error_message = "Ingress requires a valid port/transport, one 100% traffic weight, and a matching revision suffix."
  }
}

variable "container_app_zone_redundancy_enabled" {
  description = "Enable zone redundancy for the Container Apps environment."
  type        = bool
  default     = false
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

variable "container_app_revision_mode" {
  description = "Revision mode for the Container App. Single is the safer default for startup migrations."
  type        = string
  default     = "Single"

  validation {
    condition     = contains(["Single", "Multiple"], var.container_app_revision_mode)
    error_message = "container_app_revision_mode must be Single or Multiple."
  }
}

variable "app_admin_username" {
  description = "Username for the Collaboration application's admin account."
  type        = string
  default     = "admin"
}

variable "app_cookie_secure" {
  description = "Require Secure cookies when the app is behind HTTPS ingress."
  type        = bool
  default     = true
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
  description = "Path to the bundled frontend assets inside the application container."
  type        = string
  default     = "/app/static"
}

variable "budget_amount" {
  description = "Combined budget for the app/DB and managed infrastructure Resource Groups in the subscription billing currency. Notifications only; no spending cap."
  type        = number
  default     = 60
}

variable "budget_additional_resource_group_names" {
  description = "Optional additional Resource Groups included in the combined app budget, for example a previous managed RG after an environment rename."
  type        = list(string)
  default     = []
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
  description = "Budget start date, first day of a month in UTC."
  type        = string
  default     = "2026-12-01T00:00:00Z"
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
  default     = "VSEDHRRGTFS001"
}

variable "foundation_state_container_name" {
  description = "Blob container holding the foundation Terraform state."
  type        = string
  default     = "vsedhrcntfdn001"
}

variable "foundation_state_key" {
  description = "State blob key used by the foundation stack."
  type        = string
  default     = "foundation.tfstate"
}
