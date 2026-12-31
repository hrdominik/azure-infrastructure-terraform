# ------------------------------------------------------------------------------
# General / Subscription / Naming / Tagging
# ------------------------------------------------------------------------------

variable "subscription_id" {
  description = "Azure Subscription ID for the Terraform state bootstrap resources."
  type        = string
}

variable "location" {
  description = "Azure region for the state Resource Group and Storage Account. Defaults to germanywestcentral (typical non-DB region on Visual Studio Enterprise subscriptions)."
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
  description = "Technical and operational owner tag value."
  type        = string
  default     = "owner"
}

variable "workload_function" {
  description = "Function tag describing the purpose of this stack."
  type        = string
  default     = "Platform / IaC"
}

variable "service_name" {
  description = "Optional Service tag override; null defaults to \"Terraform Remote State\"."
  type        = string
  default     = null
}

variable "extra_tags" {
  description = "Additional custom tags merged onto all resources."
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
  default     = "TFS"

  validation {
    condition     = can(regex("^[A-Za-z0-9-]+$", var.name_component)) && length(replace(var.name_component, "-", "")) >= 2 && length(replace(var.name_component, "-", "")) <= 12
    error_message = "name_component must contain 2-12 alphanumeric characters (hyphens are stripped)."
  }
}

# ------------------------------------------------------------------------------
# State Storage Account & Project Containers
# ------------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Optional Resource Group name override; null derives <name_prefix>RG<name_component>001."
  type        = string
  default     = null
}

variable "storage_account_name" {
  description = "Optional globally unique Storage Account name override (3-24 lowercase alphanumeric characters); null derives lowercase <name_prefix>sta<name_component>001."
  type        = string
  default     = null

  validation {
    condition     = var.storage_account_name == null ? true : can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "storage_account_name must be null or 3-24 lowercase alphanumeric characters (no hyphens or special characters)."
  }
}

variable "account_replication_type" {
  description = "Storage replication type. LRS is cheapest; ZRS adds zone redundancy."
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "GZRS"], var.account_replication_type)
    error_message = "account_replication_type must be LRS, ZRS, GRS, or GZRS."
  }
}

variable "shared_access_key_enabled" {
  description = "Allow Storage Account access keys. Keep false to enforce Entra ID RBAC (use_azuread_auth = true)."
  type        = bool
  default     = false
}

variable "grant_current_user_blob_contributor" {
  description = "Assign 'Storage Blob Data Contributor' on the Storage Account to the currently logged-in Azure CLI user."
  type        = bool
  default     = true
}

variable "blob_soft_delete_retention_days" {
  description = "Retention period in days for blob soft delete (1-365)."
  type        = number
  default     = 7
}

variable "container_soft_delete_retention_days" {
  description = "Retention period in days for container soft delete (1-365)."
  type        = number
  default     = 7
}

variable "project_containers" {
  description = "List of Blob Container names — add one entry per Terraform project/stack."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.project_containers : can(regex("^[a-z0-9]([a-z0-9-]{1,61}[a-z0-9])?$", c))])
    error_message = "Each container name must be 3-63 lowercase alphanumeric characters or hyphens, starting and ending with a letter or number."
  }
}
