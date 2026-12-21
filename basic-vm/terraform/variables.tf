# ------------------------------------------------------------------------------
# General / Subscription / Tagging
# ------------------------------------------------------------------------------

variable "subscription_id" {
  description = "Azure Subscription ID to deploy resources into."
  type        = string
}

variable "location" {
  description = "Azure region for all resources (e.g. germanywestcentral, westeurope)."
  type        = string
  default     = "germanywestcentral"
}

variable "project_name" {
  description = "Short project identifier used in resource naming (lowercase alphanumeric + hyphens)."
  type        = string
  default     = "basic-vm"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment name for tagging and naming (e.g. Personal, Dev, Prod)."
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
# Resource Group & Naming Overrides
# ------------------------------------------------------------------------------

variable "resource_group_name" {
  description = "Optional custom Resource Group name. Defaults to VSEDHRRG<PROJECT>001."
  type        = string
  default     = null
}

# ------------------------------------------------------------------------------
# Networking (VNet, Subnet, NSG, Public IP)
# ------------------------------------------------------------------------------

variable "vnet_name" {
  description = "Optional custom VNet name. Defaults to VSEDHRVNET<PROJECT>001."
  type        = string
  default     = null
}

variable "vnet_address_space" {
  description = "Address space for the Virtual Network."
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "subnet_name" {
  description = "Optional workload subnet name. Defaults to VSEDHRSNET<PROJECT>001."
  type        = string
  default     = null
}

variable "subnet_address_prefixes" {
  description = "Address prefixes for the workload subnet."
  type        = list(string)
  default     = ["10.10.1.0/24"]
}

variable "nsg_name" {
  description = "Optional custom NSG name. Defaults to VSEDHRNSG<PROJECT>001."
  type        = string
  default     = null
}

variable "public_ip_name" {
  description = "Optional custom Public IP name. Defaults to VSEDHRPIP<PROJECT>001."
  type        = string
  default     = null
}

variable "public_ip_sku" {
  description = "SKU for the Public IP (Standard is required since Basic SKU retirement)."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard"], var.public_ip_sku)
    error_message = "public_ip_sku must be Standard."
  }
}

variable "public_ip_allocation_method" {
  description = "Allocation method for the Public IP (Static required for Standard SKU)."
  type        = string
  default     = "Static"
}

variable "public_ip_domain_name_label" {
  description = "Optional DNS label for the Public IP (<label>.<location>.cloudapp.azure.com). Useful for free HTTPS via Caddy without a custom domain."
  type        = string
  default     = null
}

variable "nic_name" {
  description = "Optional custom Network Interface name. Defaults to VSEDHRNIC<PROJECT>001."
  type        = string
  default     = null
}

# ------------------------------------------------------------------------------
# NSG Rules
# ------------------------------------------------------------------------------

variable "ssh_allowed_source_prefixes" {
  description = "List of CIDR blocks allowed to connect via SSH (port 22). Restrict to your own IP, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = length(var.ssh_allowed_source_prefixes) > 0
    error_message = "Provide at least one CIDR block for ssh_allowed_source_prefixes (e.g. your public IP /32)."
  }
}

variable "http_allowed_source_prefixes" {
  description = "List of CIDR blocks allowed to connect via HTTP (port 80)."
  type        = list(string)
  default     = ["*"]
}

variable "https_allowed_source_prefixes" {
  description = "List of CIDR blocks allowed to connect via HTTPS (port 443)."
  type        = list(string)
  default     = ["*"]
}

variable "allow_direct_app_port" {
  description = "If true, opens app_port directly in the NSG (not needed when routing through Caddy on 80/443)."
  type        = bool
  default     = false
}

variable "app_port" {
  description = "Internal/optional direct port for the application container."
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

variable "vm_name" {
  description = "Optional custom VM name. Defaults to VSEDHRVM<PROJECT>001."
  type        = string
  default     = null
}

variable "vm_size" {
  description = "Azure VM size. Standard_B1ms provides 1 vCPU and 2 GiB RAM (cost-optimized)."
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
  description = "Create a swapfile via cloud-init to protect the 2 GB RAM VM against OOM kills."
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
# Azure Container Registry (ACR)
# ------------------------------------------------------------------------------

variable "enable_acr" {
  description = "Provision an Azure Container Registry (Basic SKU) and grant the VM Managed Identity AcrPull."
  type        = bool
  default     = true
}

variable "acr_name" {
  description = "Globally unique name for the Azure Container Registry (5-50 lowercase alphanumeric characters, no hyphens)."
  type        = string
  default     = null

  validation {
    condition     = var.acr_name == null || can(regex("^[a-z0-9]{5,50}$", var.acr_name))
    error_message = "acr_name must be 5-50 lowercase alphanumeric characters (no hyphens or special characters)."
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

# ------------------------------------------------------------------------------
# Budget (Monthly Cost Guardrail)
# ------------------------------------------------------------------------------

variable "enable_budget" {
  description = "Create a monthly Azure Consumption Budget on the Resource Group."
  type        = bool
  default     = true
}

variable "budget_name" {
  description = "Optional custom budget name. Defaults to VSEDHRBUD<PROJECT>001."
  type        = string
  default     = null
}

variable "budget_amount" {
  description = "Monthly budget limit in subscription billing currency (45 = €45 on EUR subscriptions)."
  type        = number
  default     = 45
}

variable "budget_start_date" {
  description = "First day of the month for the budget period in RFC3339 format (e.g. 2026-12-01T00:00:00Z)."
  type        = string
  default     = "2026-12-01T00:00:00Z"

  validation {
    condition     = can(regex("^[0-9]{4}-[0-9]{2}-01T00:00:00Z$", var.budget_start_date))
    error_message = "budget_start_date must be the first day of a month in format YYYY-MM-01T00:00:00Z."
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

# ------------------------------------------------------------------------------
# Application / Cloud-Init (Consulting Time Tracker Collaboration)
# ------------------------------------------------------------------------------

variable "app_directory" {
  description = "Target directory on the VM for Docker Compose and Caddy configuration."
  type        = string
  default     = "/opt/apps/ctt-collaboration"
}

variable "app_image_repository" {
  description = "Container image repository name (without registry prefix when enable_acr = true, or full image path when enable_acr = false)."
  type        = string
  default     = "ctt-collaboration"
}

variable "app_image_tag" {
  description = "Container image tag to deploy."
  type        = string
  default     = "latest"
}

variable "postgres_image" {
  description = "PostgreSQL container image."
  type        = string
  default     = "postgres:17-alpine"
}

variable "caddy_image" {
  description = "Caddy reverse proxy container image."
  type        = string
  default     = "caddy:2-alpine"
}

variable "app_domain" {
  description = "Custom domain for automatic Let's Encrypt HTTPS via Caddy (e.g. ctt.example.com). Leave empty to use HTTP (:80) or the Azure Public IP FQDN if configured."
  type        = string
  default     = ""
}

variable "use_azure_fqdn_for_https" {
  description = "If true and app_domain is empty while public_ip_domain_name_label is set, Caddy will use <label>.<location>.cloudapp.azure.com for automatic HTTPS."
  type        = bool
  default     = true
}

variable "postgres_db" {
  description = "PostgreSQL database name."
  type        = string
  default     = "ctt_collab"
}

variable "postgres_user" {
  description = "PostgreSQL username."
  type        = string
  default     = "ctt"
}

variable "postgres_password" {
  description = "PostgreSQL password."
  type        = string
  sensitive   = true
}

variable "app_secret_key" {
  description = "Application SECRET_KEY (at least 32 random characters)."
  type        = string
  sensitive   = true

  validation {
    condition     = length(var.app_secret_key) >= 32
    error_message = "app_secret_key must be at least 32 characters long."
  }
}

variable "app_admin_username" {
  description = "Admin username for /admin login."
  type        = string
  default     = "admin"
}

variable "app_admin_password_hash" {
  description = "Argon2id password hash for the admin user (raw $argon2id$... string, no $$ escaping needed)."
  type        = string
  sensitive   = true

  validation {
    condition     = startswith(var.app_admin_password_hash, "$argon2")
    error_message = "app_admin_password_hash must be a valid Argon2 hash starting with $argon2."
  }
}

variable "app_cookie_secure" {
  description = "Set COOKIE_SECURE on the backend. Should be true whenever HTTPS is enabled."
  type        = bool
  default     = null
}

variable "app_rate_limit_max_attempts" {
  description = "Max auth attempts per rate-limit window."
  type        = number
  default     = 10
}

variable "app_rate_limit_window_seconds" {
  description = "Rate-limit window duration in seconds."
  type        = number
  default     = 60
}
