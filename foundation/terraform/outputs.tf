output "resource_group_name" {
  description = "Resource Group containing the shared registry."
  value       = azurerm_resource_group.this.name
}

output "acr_name" {
  description = "Shared Azure Container Registry name."
  value       = azurerm_container_registry.this.name
}

output "acr_login_server" {
  description = "Shared Azure Container Registry login server."
  value       = azurerm_container_registry.this.login_server
}

output "acr_id" {
  description = "Shared Azure Container Registry resource ID."
  value       = azurerm_container_registry.this.id
}