output "subscription_id" {
  description = "Subscription used by this stack and its operational commands."
  value       = var.subscription_id
}

output "resource_group_name" {
  description = "Resource Group containing the app, VNet and database."
  value       = azurerm_resource_group.this.name
}

output "container_app_name" {
  description = "Azure Container App name."
  value       = azurerm_container_app.this.name
}

output "container_app_environment_name" {
  description = "Container Apps managed environment name for hostname/certificate commands."
  value       = azurerm_container_app_environment.this.name
}

output "container_app_url" {
  description = "Public HTTPS URL formed from the app name and Container Apps environment default domain."
  value       = "https://${azurerm_container_app.this.name}.${azurerm_container_app_environment.this.default_domain}"
}

output "custom_domain_verification_id" {
  description = "TXT value for optional custom-domain verification."
  value       = azurerm_container_app.this.custom_domain_verification_id
  sensitive   = true
}

output "postgresql_fqdn" {
  description = "Private PostgreSQL FQDN; resolves only within the linked VNet."
  value       = azurerm_postgresql_flexible_server.this.fqdn
}

output "acr_name" {
  description = "Shared registry name from the foundation state."
  value       = data.terraform_remote_state.foundation.outputs.acr_name
}

output "acr_login_server" {
  description = "Shared registry login server from the foundation state."
  value       = data.terraform_remote_state.foundation.outputs.acr_login_server
}
