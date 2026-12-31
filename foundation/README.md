# foundation

Terraform stack that provisions a shared Azure Container Registry (ACR) with Entra ID RBAC and a monthly Resource Group budget. Downstream stacks (`app-container`, `app-service`, and optionally `basic-vm`) read the registry outputs from this stack's remote state.

## Infrastructure Overview

| Component | Configuration |
| --- | --- |
| Resource Group | Derived from `name_component` (or `resource_group_name` override) |
| Container Registry (ACR) | `Basic` SKU (configurable), admin user disabled, configurable public network access |
| RBAC | `AcrPush` assigned to the currently authenticated Azure CLI user |
| Budget | Resource Group Consumption Budget with actual and forecasted email alerts (notifications only) |

## Prerequisites

- Terraform `>= 1.5`, Azure CLI (`az login`), GNU `make`, and `jq`
- [`bootstrap/`](../bootstrap/README.md) applied with a state container for this stack (default `myorgcntfdn001`)
- Permissions to create Resource Groups, Container Registries, Role Assignments, and Consumption Budgets

## Configuration

```bash
cd foundation
cp .env.example .env
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=../bootstrap/terraform output -json backend_env \
  | jq -er '."<foundation-container-name>"' \
  > .env.backend
```

Key variables in `terraform/terraform.tfvars`:

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `subscription_id` | Yes | — | Target Azure subscription ID |
| `location` | No | `germanywestcentral` | Azure region |
| `name_prefix` / `name_component` | No | `MYORG` / `FDN` | Identifiers used to derive resource names |
| `acr_name` | No | `null` | Optional globally unique ACR name override (5–50 lowercase alphanumeric) |
| `acr_sku` | No | `Basic` | `Basic`, `Standard`, or `Premium` |
| `acr_public_network_access_enabled` | No | `true` | Allow authenticated public registry access |
| `budget_amount` | No | `10` | Monthly alert threshold in subscription currency |
| `budget_start_date` | Yes | — | First day of current/future month in UTC (`YYYY-MM-01T00:00:00Z`) |
| `budget_notification_emails` | Yes | — | Recipient email list for budget alerts |

## Quick Start

```bash
make azure-login
make prepare
make apply
make output
```

Useful operational targets: `make show`, `make list`, `make refresh`, `make destroy`.

## Documentation

- [Azure Container Registry Documentation](https://learn.microsoft.com/en-us/azure/container-registry/)
- [ACR Roles and Permissions](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-roles)
- [Azure Cost Management Budgets](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)
