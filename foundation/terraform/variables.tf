variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "location" {
  description = "Azure region for the Resource Group and Container Registry. Defaults to germanywestcentral (typical non-DB region on Visual Studio Enterprise subscriptions)."
  type        = string
  default     = "germanywestcentral"

  validation {
    condition     = can(regex("^[a-z0-9]+$", lower(var.location)))
    error_message = "location must be a valid Azure region short name (for example germanywestcentral or northeurope)."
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
  description = "Function tag describing the purpose of this stack."
  type        = string
  default     = "Shared Container Registry"
}

variable "service_name" {
  description = "Optional Service tag override; null defaults to \"foundation\"."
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
  default     = "FDN"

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

variable "acr_name" {
  description = "Optional globally unique lowercase alphanumeric ACR name override; null derives lowercase <name_prefix>acr<name_component>001."
  type        = string
  default     = null

  validation {
    condition     = var.acr_name == null ? true : can(regex("^[a-z0-9]{5,50}$", var.acr_name))
    error_message = "acr_name must be null or contain 5-50 lowercase letters and numbers."
  }
}

variable "acr_sku" {
  description = "SKU for Azure Container Registry. Basic is the most cost-effective tier."
  type        = string
  default     = "Basic"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.acr_sku)
    error_message = "acr_sku must be Basic, Standard, or Premium."
  }
}

variable "acr_admin_enabled" {
  description = "Enable ACR admin user. Keep false to rely on Managed Identity (AcrPull) + az acr login."
  type        = bool
  default     = false
}

variable "acr_public_network_access_enabled" {
  description = "Allow public authenticated network access to the Container Registry."
  type        = bool
  default     = true
}

variable "budget_amount" {
  description = "Monthly Resource Group budget in the subscription billing currency. Notifications only; no spending cap."
  type        = number
  default     = 10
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
  description = "Percentage threshold for forecasted spend alert."
  type        = number
  default     = 100
}
