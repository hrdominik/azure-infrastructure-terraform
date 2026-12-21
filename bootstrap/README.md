# terraform-azure-bootstrap

**Bootstrap stack for the Azure Storage Account hosting Terraform remote state — with one private Blob Container per project.**

## Overview

This stack creates the central Azure Storage Account used by all other Terraform stacks in this repository (`basic-vm`, `github-runner`, `n8n`, and any future projects).

Each project gets its own isolated private Blob Container inside the Storage Account by adding an entry to `project_containers`. Because this stack bootstraps the remote backend itself, it intentionally keeps a local `terraform.tfstate`.

Names follow the [repository convention](../README.md#resource-naming): the example Resource Group is `VSEDHRRGTFS001`, the Storage Account is `vsedhrstatfs001`, and the `basic-vm` container is `vsedhrcntbasicvm001`. Storage Account and container names must be lowercase; the Storage Account name must also be globally unique.

## Design Decisions

| Decision | Rationale |
|---|---|
| **Standard LRS StorageV2** | Lowest cost (~€0.02–€0.10/month for Terraform state files) |
| **Blob Versioning + 7-day Soft Delete** | Protects against accidental state corruption or deletion at negligible cost |
| **Storage Account `CanNotDelete` lock** | Prevents accidental deletion of the Storage Account through Azure Resource Manager |
| **Entra ID Auth (`shared_access_key_enabled = false`)** | No static Storage Account keys; Terraform authenticates via `az login` (`use_azuread_auth = true`) and `Storage Blob Data Contributor` RBAC |
| **One Container per Project** | Clean isolation between independent stacks; adding a new project is a one-line change in `project_containers` |

The deploying identity needs `Microsoft.Authorization/locks/write` permission. The lock does not prevent blob deletion through the storage data plane; versioning and soft delete provide separate recovery protection. Terraform manages the lock and can remove it during `destroy`, so it is not protection against a Terraform destroy of this stack. See [Azure resource locks](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/lock-resources).

With AzureRM 4.x, the provider disables Storage Account data-plane checks because this stack does not manage `queue_properties` or `static_website`; these inline blocks cannot be used with this setting. Storage containers use the Resource Manager API, and the remote-state backend uses Entra ID.

## Usage

```bash
cd bootstrap
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
# Edit terraform/terraform.tfvars (subscription_id, globally unique storage_account_name)

make azure-login
make prepare
make apply
```

### Passing Backend Config to `basic-vm`

After `make apply`, export the generated backend settings directly into `basic-vm/.env.backend` (git-ignored):

```bash
terraform -chdir=terraform output -raw basic_vm_backend_env > ../basic-vm/.env.backend
```

`basic_vm_container_name` must match an entry in `project_containers`. If you change the `basic-vm` container name, update both values before applying. Otherwise the exported container name is empty and `basic-vm` refuses backend initialization.

### Adding a New Project Later

1. Append the new project's convention-compliant container name to `project_containers` in `bootstrap/terraform/terraform.tfvars`.
2. Run `make prepare && make apply` in `bootstrap/`.
3. Point the new project's backend configuration at that container name.

For existing deployments, see the migration warning in the root naming convention before changing a Storage Account or container name.

## Cost Estimate

| Resource | Estimated Monthly Cost |
|---|---|
| Storage Account (`Standard_LRS`, < 1 GB state + versions) | ~€0.02–€0.10 |
| Resource Group, Containers, RBAC | €0 |
| **Total** | **< €0.15/month** |
