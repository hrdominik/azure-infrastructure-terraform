output "state_resource_group_name" {
  description = "Resource Group name containing the Terraform state Storage Account."
  value       = azurerm_resource_group.this.name
}

output "state_storage_account_name" {
  description = "Storage Account name for Terraform remote state backends."
  value       = azurerm_storage_account.this.name
}

output "state_containers" {
  description = "Created Blob Containers (one per Terraform project)."
  value       = sort(keys(azurerm_storage_container.projects))
}

output "basic_vm_backend_env" {
  description = "Copy-paste values for basic-vm/.env.backend (or basic-vm/Makefile)."
  value       = <<-EOT
    STATE_RG_NAME=${azurerm_resource_group.this.name}
    STATE_STORAGE_ACCOUNT=${azurerm_storage_account.this.name}
    STATE_CONTAINER_NAME=${try(azurerm_storage_container.projects[var.basic_vm_container_name].name, "")}
  EOT
}
