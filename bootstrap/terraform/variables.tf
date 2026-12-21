# ------------------------------------------------------------------------------
# General / Subscription / Tagging
# ------------------------------------------------------------------------------

variable "subscription_id" {
  description = "Azure Subscription ID for the Terraform state bootstrap resources."
  type        = string
}

variable "location" {
  description = "Azure region for the state Resource Group and Storage Account."
  type        = string
  default     = "germanywestcentral"
}

variable "environment" {
  description = "Environment tag value."
  type        = string
  default     = "Personal"
}

variable "owner" {
  description = "Technical and operational owner tag value."
  type        = string
  default     = "dominik.hoehr"
}

variable "extra_tags" {
  description = "Additional custom tags merged onto all resources."
  type        = map(string)
  default     = {}
}

# ------------------------------------------------------------------------------
# State Storage Account & Project Containers
# ------------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Resource Group name for the Terraform remote state storage."
  type        = string
  default     = "VSEDHRRGTFS001"
}

variable "storage_account_name" {
  description = "Globally unique Storage Account name (3-24 lowercase alphanumeric characters, no hyphens)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "storage_account_name must be 3-24 lowercase alphanumeric characters (no hyphens or special characters)."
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
  default = [
    "vsedhrcntbasicvm001",
    "vsedhrcntghrunner001",
    "vsedhrcntn8n001",
  ]

  validation {
    condition     = alltrue([for c in var.project_containers : can(regex("^[a-z0-9]([a-z0-9-]{1,61}[a-z0-9])?$", c))])
    error_message = "Each container name must be 3-63 lowercase alphanumeric characters or hyphens, starting and ending with a letter or number."
  }
}

variable "basic_vm_container_name" {
  description = "Name of the basic-vm container in project_containers, used for the backend output."
  type        = string
  default     = "vsedhrcntbasicvm001"
}
