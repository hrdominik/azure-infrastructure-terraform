# bootstrap

Terraform stack that provisions the central Azure Storage Account and private Blob Containers used as the remote state backend by all other stacks in this repository.

> This stack intentionally keeps a local state (`terraform/terraform.tfstate`) because it creates the remote backend itself.

## Infrastructure Overview

| Component | Configuration |
| --- | --- |
| Resource Group | Hosts the state Storage Account |
| Storage Account | `StorageV2`, `Standard_LRS` (configurable), TLS 1.2, HTTPS-only, public blob access disabled, blob versioning + 7-day soft delete |
| Authentication | Entra ID RBAC (`shared_access_key_enabled = false`, `default_to_oauth_authentication = true`) + optional `Storage Blob Data Contributor` assignment for the deploying CLI user |
| Blob Containers | One private container per entry in `project_containers` |

## Prerequisites

- Terraform `>= 1.5`, Azure CLI (`az login`), GNU `make`, and `jq`
- Permissions to create Resource Groups, Storage Accounts, Blob Containers, and Role Assignments in the target subscription

## Configuration

```bash
cd bootstrap
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Key variables in `terraform/terraform.tfvars`:

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `subscription_id` | Yes | — | Target Azure subscription ID |
| `location` | No | `germanywestcentral` | Azure region |
| `name_prefix` / `name_component` | No | `MYORG` / `TFS` | Identifiers used to derive RG and Storage Account names |
| `resource_group_name` / `storage_account_name` | No | `null` | Optional overrides (Storage Account must be globally unique, 3–24 lowercase alphanumeric) |
| `project_containers` | Yes | — | List of private container names (one per project stack) |
| `account_replication_type` | No | `LRS` | `LRS`, `ZRS`, `GRS`, or `GZRS` |
| `grant_current_user_blob_contributor` | No | `true` | Grants the active `az login` user RBAC access to state blobs |

## Quick Start

```bash
make azure-login
make prepare
make apply
```

### Export Backend Config for Another Stack

After `make apply`, export the generated `.env.backend` snippet for any container listed in `project_containers`:

```bash
terraform -chdir=terraform output -json backend_env \
  | jq -er '."<container-name>"' \
  > ../<stack-folder>/.env.backend
```

To add a new stack later, append its container name to `project_containers` in `terraform/terraform.tfvars` and re-run `make prepare && make apply`.

## Documentation

- [Store Terraform State in Azure Storage](https://learn.microsoft.com/en-us/azure/developer/terraform/store-state-in-azure-storage)
- [Azure Storage Account Overview](https://learn.microsoft.com/en-us/azure/storage/common/storage-account-overview)
- [Authorize Access to Blobs Using Microsoft Entra ID](https://learn.microsoft.com/en-us/azure/storage/blobs/authorize-access-azure-active-directory)
