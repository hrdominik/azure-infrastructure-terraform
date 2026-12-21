output "resource_group_name" {
  description = "Name of the created Resource Group."
  value       = azurerm_resource_group.this.name
}

output "vm_name" {
  description = "Name of the Linux VM."
  value       = azurerm_linux_virtual_machine.this.name
}

output "vm_public_ip" {
  description = "Static Public IP address of the VM."
  value       = azurerm_public_ip.this.ip_address
}

output "vm_fqdn" {
  description = "Azure-managed FQDN of the Public IP (if public_ip_domain_name_label is set)."
  value       = azurerm_public_ip.this.fqdn
}

output "ssh_command" {
  description = "SSH command to connect to the VM."
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.this.ip_address}"
}

output "acr_name" {
  description = "Name of the Azure Container Registry (if enabled)."
  value       = var.enable_acr ? azurerm_container_registry.this[0].name : null
}

output "acr_login_server" {
  description = "Login server URL of the Azure Container Registry (if enabled)."
  value       = var.enable_acr ? azurerm_container_registry.this[0].login_server : null
}

output "app_image_full" {
  description = "Full container image reference configured in docker-compose.yml."
  value       = local.app_image_full
}

output "app_url" {
  description = "URL where the application will be reachable once deployed."
  value       = local.https_enabled ? "https://${local.caddy_site_address}" : "http://${azurerm_public_ip.this.ip_address}"
}

output "remote_deploy_command" {
  description = "Command to pull and start/update the Docker Compose stack on the VM."
  value       = "ssh ${var.admin_username}@${azurerm_public_ip.this.ip_address} '${var.app_directory}/deploy.sh'"
}
