# ------------------------------------------------------------------------------
# General / Subscription / Naming / Tagging
# ------------------------------------------------------------------------------

variable "subscription_id" {
  description = "Azure Subscription ID to deploy resources into."
  type        = string
}

variable "location" {
  description = "Azure region for all resources. Defaults to germanywestcentral (typical non-DB region on Visual Studio Enterprise subscriptions)."
  type        = string
  default     = "germanywestcentral"

  validation {
    condition     = can(regex("^[a-z0-9]+$", lower(var.location)))
    error_message = "location must be a valid Azure region short name (for example germanywestcentral or northeurope)."
  }
}

variable "environment" {
  description = "Environment tag value (e.g. Personal, Dev, Prod)."
  type        = string
  default     = "Personal"
}

variable "owner" {
  description = "Technical and operational owner tag value."
  type        = string
  default     = "owner"
}

variable "workload_function" {
  description = "Function tag describing the purpose of the VM workload."
  type        = string
  default     = "Web Hosting"
}

variable "service_name" {
  description = "Optional Service tag override; null derives lowercase name_component."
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
  default     = "BASICVM"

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

# ------------------------------------------------------------------------------
# Optional Shared Foundation ACR Integration
# ------------------------------------------------------------------------------

variable "enable_acr" {
  description = "Use the shared Azure Container Registry from the foundation stack and grant the VM AcrPull."
  type        = bool
  default     = true
}

variable "foundation_state_resource_group_name" {
  description = "Resource Group containing the Terraform state Storage Account."
  type        = string
  default     = "MYORGRGTFS001"
}

variable "foundation_state_storage_account_name" {
  description = "Storage Account containing the foundation Terraform state (required when enable_acr is true)."
  type        = string
  default     = ""
}

variable "foundation_state_container_name" {
  description = "Blob container containing the foundation Terraform state."
  type        = string
  default     = "myorgcntfdn001"
}

variable "foundation_state_key" {
  description = "State blob key for the foundation stack."
  type        = string
  default     = "foundation.tfstate"
}

# ------------------------------------------------------------------------------
# Networking & NSG Rules
# ------------------------------------------------------------------------------

variable "vnet_address_space" {
  description = "Address space for the Virtual Network."
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "subnet_address_prefixes" {
  description = "Address prefixes for the workload subnet."
  type        = list(string)
  default     = ["10.10.1.0/24"]
}

variable "public_ip_domain_name_label" {
  description = "Optional DNS label for the Public IP (<label>.<location>.cloudapp.azure.com)."
  type        = string
  default     = null
}

variable "ssh_allowed_source_prefixes" {
  description = "List of CIDR blocks allowed to connect via SSH (port 22). Restrict to your own IP, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = length(var.ssh_allowed_source_prefixes) > 0
    error_message = "Provide at least one CIDR block for ssh_allowed_source_prefixes (e.g. your public IP /32)."
  }
}

variable "allow_http" {
  description = "Allow inbound HTTP (port 80) in the NSG. Disable for non-web workloads."
  type        = bool
  default     = true
}

variable "http_allowed_source_prefixes" {
  description = "List of CIDR blocks allowed to connect via HTTP (port 80) when allow_http is true."
  type        = list(string)
  default     = ["*"]
}

variable "allow_https" {
  description = "Allow inbound HTTPS (port 443) in the NSG. Disable for non-web workloads."
  type        = bool
  default     = true
}

variable "https_allowed_source_prefixes" {
  description = "List of CIDR blocks allowed to connect via HTTPS (port 443) when allow_https is true."
  type        = list(string)
  default     = ["*"]
}

variable "allow_direct_app_port" {
  description = "If true, opens app_port directly in the NSG (not needed when routing through a reverse proxy on 80/443)."
  type        = bool
  default     = false
}

variable "app_port" {
  description = "Optional direct inbound port for the workload when allow_direct_app_port is true."
  type        = number
  default     = 8000
}

variable "app_direct_allowed_source_prefixes" {
  description = "CIDR blocks allowed to access app_port directly when allow_direct_app_port is true."
  type        = list(string)
  default     = ["*"]
}

# ------------------------------------------------------------------------------
# Virtual Machine
# ------------------------------------------------------------------------------

# Note: Visual Studio Enterprise subscriptions frequently restrict B-series SKUs
# (NotAvailableForSubscription / zero quota) in regions like germanywestcentral.
# Check available SKUs via `az vm list-skus --location <region> --resource-type virtualMachines`
# and switch vm_size (e.g. Standard_D2als_v7) in terraform.tfvars if needed.
variable "vm_size" {
  description = "Azure VM size. Standard_B1ms is cheapest when permitted; on Visual Studio Enterprise subscriptions B-series may be restricted (use e.g. Standard_D2als_v7)."
  type        = string
  default     = "Standard_B1ms"
}

variable "admin_username" {
  description = "Admin username on the Linux VM."
  type        = string
  default     = "azureuser"
}

variable "ssh_public_key" {
  description = "SSH public key string (e.g. ssh-ed25519 AAAA...) for VM login. Password auth is disabled."
  type        = string

  validation {
    condition     = can(regex("^(ssh-(rsa|ed25519)|ecdsa-sha2-nistp(256|384|521)) ", trimspace(var.ssh_public_key)))
    error_message = "ssh_public_key must be a valid OpenSSH public key (e.g. starting with ssh-ed25519 or ssh-rsa)."
  }
}

variable "os_disk_size_gb" {
  description = "OS disk size in GB."
  type        = number
  default     = 30
}

variable "os_disk_storage_account_type" {
  description = "Managed disk storage type. Standard_LRS is cheapest; StandardSSD_LRS gives faster I/O."
  type        = string
  default     = "Standard_LRS"

  validation {
    condition     = contains(["Standard_LRS", "StandardSSD_LRS", "Premium_LRS"], var.os_disk_storage_account_type)
    error_message = "os_disk_storage_account_type must be Standard_LRS, StandardSSD_LRS, or Premium_LRS."
  }
}

variable "os_image" {
  description = "Source image reference for the Linux VM."
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = string
  })
  default = {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}

variable "enable_swap" {
  description = "Create a swapfile via cloud-init to protect small-RAM VMs against OOM kills."
  type        = bool
  default     = true
}

variable "swap_size_mb" {
  description = "Swapfile size in MB when enable_swap is true."
  type        = number
  default     = 2048
}

variable "enable_auto_shutdown" {
  description = "Enable daily auto-shutdown schedule on the VM to save compute costs."
  type        = bool
  default     = false
}

variable "auto_shutdown_time" {
  description = "Daily auto-shutdown time in HHmm format (e.g. 2300)."
  type        = string
  default     = "2300"
}

variable "auto_shutdown_timezone" {
  description = "Timezone for the auto-shutdown schedule."
  type        = string
  default     = "W. Europe Standard Time"
}

# ------------------------------------------------------------------------------
# Budget (Monthly Cost Guardrail)
# ------------------------------------------------------------------------------

variable "enable_budget" {
  description = "Create a Resource Group Azure Consumption Budget."
  type        = bool
  default     = true
}

variable "budget_amount" {
  description = "Budget limit in subscription billing currency (notifications only; no spending cap)."
  type        = number
  default     = 45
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
  description = "First day of the current or a future month for the budget period in UTC (YYYY-MM-01T00:00:00Z). Required when enable_budget is true."
  type        = string
  default     = null

  validation {
    condition     = var.budget_start_date == null ? true : can(regex("^[0-9]{4}-[0-9]{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "budget_start_date must be null or the first day of a month in format YYYY-MM-01T00:00:00Z."
  }
}

variable "budget_notification_emails" {
  description = "Email addresses notified when budget thresholds are exceeded."
  type        = list(string)
  default     = []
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
