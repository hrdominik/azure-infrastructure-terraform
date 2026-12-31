# azure-infrastructure-terraform

Modular, cost-optimized Terraform templates for running workloads on Microsoft Azure. Each directory is a self-contained stack with its own `Makefile`, Terraform configuration, and example config files.

## Projects

| Directory | Purpose | Status |
| --- | --- | --- |
| [`bootstrap/`](bootstrap/README.md) | Azure Storage Account (`Standard_LRS`, Entra ID RBAC, blob versioning) for Terraform remote state with one private container per stack. | Ready |
| [`foundation/`](foundation/README.md) | Shared Azure Container Registry (`Basic`, Entra ID RBAC) with its own remote state and Resource Group budget. | Ready |
| [`basic-vm/`](basic-vm/README.md) | Single Linux VM with VNet, NSG, static Public IP, cloud-init (Docker + optional swap), optional Foundation ACR pull, and Resource Group budget. | Ready |
| [`app-container/`](app-container/README.md) | Azure Container Apps (Consumption, scale-to-zero) with private PostgreSQL Flexible Server, VNet/Private DNS, and Foundation ACR pull. | Ready |
| [`app-service/`](app-service/README.md) | Linux App Service custom-container stack with private PostgreSQL Flexible Server, VNet integration (optional split-region Global VNet Peering), and Foundation ACR pull. | Ready |
| [`github-runner/`](github-runner/README.md) | Cost-optimized self-hosted GitHub Actions runners using scale-to-zero Container Apps Jobs. | Concept |
| [`n8n/`](n8n/README.md) | Minimal hub-spoke VNet topology for n8n and an ephemeral DevTest VM. | Concept |

## Recommended Order

1. **`bootstrap/`** — create the remote-state Storage Account and one container per project.
2. **`foundation/`** — create the shared Container Registry (required by `app-container`, `app-service`, and optionally `basic-vm`).
3. **Workload stack** — choose `basic-vm/`, `app-container/`, or `app-service/` depending on your hosting model.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform) `>= 1.5`
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/) (`az login`)
- GNU `make` and `jq` (for exporting backend configuration from `bootstrap/`)
- Active Azure subscription (designed for low-budget / Visual Studio Enterprise subscriptions)

## Design Principles

- **Cost-first:** Minimal tiers, NSGs instead of Azure Firewall, no Log Analytics workspaces by default, and monthly Resource Group budget alerts.
- **Self-contained stacks:** Isolated remote state containers and independent `Makefile` workflows per folder.
- **Configurable via `tfvars`:** Resource names are derived in `locals.tf` from `name_prefix` and `name_component` (plus optional overrides); no secrets are committed (`.gitignore` excludes `*.tfvars`, `.env`, `.env.backend`, `*.tfstate*`, `*.tfplan`, `backups/`).

## Resource Naming

Default names follow `<PREFIX><RESOURCE><COMPONENT><NNN>` without separators (e.g., `MYORGRGAPP001`). Azure naming constraints (lowercase, length, global uniqueness) take precedence where required (Storage Accounts, ACR, PostgreSQL, Web Apps, DNS labels).

| Abbreviation | Resource |
| --- | --- |
| `RG` | Resource Group |
| `STA` / `CNT` | Storage Account / Blob Container |
| `VNET` / `SNET` / `PEER` | Virtual Network / Subnet / VNet Peering |
| `NSG` / `NSR` | Network Security Group / Security Rule |
| `PIP` / `NIC` / `IPC` | Public IP / Network Interface / IP Configuration |
| `VM` / `DSK` | Virtual Machine / OS Disk |
| `ACR` / `ID` | Container Registry / User-Assigned Managed Identity |
| `CAE` / `CA` | Container Apps Environment / Container App |
| `ASP` / `WEB` | App Service Plan / Linux Web App |
| `PSQL` / `PDNSLNK` | PostgreSQL Flexible Server / Private DNS VNet Link |
| `BUD` / `LCK` | Consumption Budget / Management Lock |

## Documentation

- [Azure Resource Naming Rules](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/resource-name-rules)
- [Store Terraform State in Azure Storage](https://learn.microsoft.com/en-us/azure/developer/terraform/store-state-in-azure-storage)
- [Terraform AzureRM Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
