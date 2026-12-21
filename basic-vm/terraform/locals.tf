locals {
  name_component      = upper(replace(var.project_name, "-", ""))
  resource_group_name = coalesce(var.resource_group_name, "VSEDHRRGP${local.name_component}001")
  vnet_name           = coalesce(var.vnet_name, "VSEDHRVNET${local.name_component}001")
  subnet_name         = coalesce(var.subnet_name, "VSEDHRSNET${local.name_component}001")
  nsg_name            = coalesce(var.nsg_name, "VSEDHRNSG${local.name_component}001")
  public_ip_name      = coalesce(var.public_ip_name, "VSEDHRPIP${local.name_component}001")
  nic_name            = coalesce(var.nic_name, "VSEDHRNIC${local.name_component}001")
  vm_name             = coalesce(var.vm_name, "VSEDHRVM${local.name_component}001")
  budget_name         = coalesce(var.budget_name, "VSEDHRBUD${local.name_component}001")

  common_tags = merge(
    {
      "Environment"        = var.environment
      "Function"           = "Web Hosting"
      "Service"            = var.project_name
      "Owner(technical)"   = var.owner
      "Owner(operational)" = var.owner
      "ManagedBy"          = "Terraform"
    },
    var.extra_tags
  )

  # Determine Caddy site address:
  # 1. Explicit custom domain -> automatic HTTPS
  # 2. Optional Azure Public IP FQDN -> automatic HTTPS
  # 3. Fallback -> HTTP on :80
  azure_fqdn = var.public_ip_domain_name_label != null ? "${var.public_ip_domain_name_label}.${var.location}.cloudapp.azure.com" : ""

  caddy_site_address = (
    var.app_domain != "" ? var.app_domain :
    (var.use_azure_fqdn_for_https && local.azure_fqdn != "" ? local.azure_fqdn : ":80")
  )

  https_enabled = local.caddy_site_address != ":80"

  # Default COOKIE_SECURE to true whenever HTTPS is active, unless explicitly overridden
  effective_cookie_secure = coalesce(var.app_cookie_secure, local.https_enabled)

  # Full container image reference
  acr_login_server = var.enable_acr ? azurerm_container_registry.this[0].login_server : ""
  app_image_full = (
    var.enable_acr
    ? "${local.acr_login_server}/${var.app_image_repository}:${var.app_image_tag}"
    : "${var.app_image_repository}:${var.app_image_tag}"
  )
}
