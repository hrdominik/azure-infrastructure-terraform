# Shared Container Registry Foundation

This stack creates the shared Azure Container Registry used by `app-container`. It has its own Resource Group, monthly notification budget, and Terraform state container.

## Design

- ACR Basic in North Europe, public authenticated endpoint, registry admin account disabled.
- Terraform grants the applying Azure CLI identity `AcrPush`; Container Apps pulls with a user-assigned managed identity granted `AcrPull`.
- The registry is shared, but its Terraform state is isolated from application resources.
- Budget alerts are notifications only; they do not cap spend.

## Prerequisites

- Terraform `>= 1.5`, Azure CLI, and an Azure subscription logged in with `az login`.
- The `foundation` state container created by `bootstrap`.
- Permission to create a Resource Group, ACR, and Resource Group budget.

## Configure and deploy

The existing bootstrap state uses `vsedhrcntfdn001` for this stack and `vsedhrcntapp001` for the app stack. Preserve all existing names in `project_containers` if changing the bootstrap configuration.

Export backend settings and configure the stack without overwriting an existing local `.env` or `terraform.tfvars`:

```bash
test -f .env || cp .env.example .env
terraform -chdir=../bootstrap/terraform output -json backend_env | jq -r '."vsedhrcntfdn001"' > .env.backend
test -f terraform/terraform.tfvars || cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

Set the subscription ID, an available globally unique ACR name, and a real budget notification address in `terraform/terraform.tfvars`. The backend values are supplied in `.env.backend`.

```bash
make prepare
make apply
make output
```

The `app-container` stack reads the registry name, login server, and resource ID from this remote state. Apply this stack before planning `app-container`.
