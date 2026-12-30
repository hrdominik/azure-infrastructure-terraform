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

output "vm_admin_username" {
  description = "SSH username configured on the VM."
  value       = var.admin_username
}

output "acr_name" {
  description = "Shared foundation ACR name, when enable_acr is true."
  value       = var.enable_acr ? data.terraform_remote_state.foundation[0].outputs.acr_name : null
}

output "acr_login_server" {
  description = "Shared foundation ACR login server, when enable_acr is true."
  value       = local.acr_login_server != "" ? local.acr_login_server : null
}
