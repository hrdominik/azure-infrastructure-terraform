variable "subscription_id" {
  description = "Azure subscription ID."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "northeurope"
}

variable "project_name" {
  description = "Short project identifier used in resource naming (lowercase alphanumeric + hyphens)."
  type        = string
  default     = "fdn"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "resource_group_name" {
  description = "Resource Group name."
  type        = string
  default     = "VSEDHRRGFDN001"
}

variable "acr_name" {
  description = "Globally unique, lowercase alphanumeric Azure Container Registry name."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{5,50}$", var.acr_name))
    error_message = "acr_name must contain 5-50 lowercase letters and numbers."
  }
}

variable "acr_sku" {
  description = "SKU for Azure Container Registry. Basic (~€4.50/month) is the most cost-effective tier."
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

variable "budget_name" {
  description = "Optional custom budget name. Defaults to VSEDHRBUD<PROJECT>001."
  type        = string
  default     = null
}

variable "budget_amount" {
  description = "Monthly Resource Group budget in the subscription billing currency. Notifications only; no spending cap."
  type        = number
  default     = 10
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
  description = "Percentage threshold for forecasted spend alert."
  type        = number
  default     = 100
}