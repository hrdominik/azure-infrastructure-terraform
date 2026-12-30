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

output "backend_env" {
  description = "Backend environment settings per project."

  value = {
    for name, container in azurerm_storage_container.projects :
    name => <<-EOT
      STATE_RG_NAME=${azurerm_resource_group.this.name}
      STATE_STORAGE_ACCOUNT=${azurerm_storage_account.this.name}
      STATE_CONTAINER_NAME=${container.name}
    EOT
  }
}
