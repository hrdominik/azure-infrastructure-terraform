output "subscription_id" {
  description = "Subscription used by this stack and its operational commands."
  value       = var.subscription_id
}

output "resource_group_name" {
  description = "Resource Group containing app, VNet and PostgreSQL."
  value       = azurerm_resource_group.this.name
}

output "app_service_name" {
  description = "Linux Web App name."
  value       = azurerm_linux_web_app.this.name
}

output "app_service_url" {
  description = "Default public HTTPS endpoint."
  value       = "https://${azurerm_linux_web_app.this.default_hostname}"
}

output "custom_domain_verification_id" {
  description = "TXT value for optional custom-domain verification."
  value       = azurerm_linux_web_app.this.custom_domain_verification_id
  sensitive   = true
}

output "postgresql_fqdn" {
  description = "PostgreSQL FQDN reachable through the linked VNet."
  value       = azurerm_postgresql_flexible_server.this.fqdn
}

output "acr_name" {
  description = "Shared registry name from Foundation."
  value       = data.terraform_remote_state.foundation.outputs.acr_name
}

output "acr_login_server" {
  description = "Shared registry login server from Foundation."
  value       = data.terraform_remote_state.foundation.outputs.acr_login_server
}
