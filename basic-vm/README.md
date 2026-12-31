# basic-vm

Terraform stack for a single cost-optimized Linux VM with Docker (via cloud-init), VNet, NSG, static Public IP, optional shared Foundation ACR pull access, optional auto-shutdown, and a monthly Resource Group budget.

## Infrastructure Overview

| Component | Configuration |
| --- | --- |
| Networking | VNet (`10.10.0.0/16`), single subnet (`10.10.1.0/24`), static `Standard` Public IP (optional Azure DNS label), NIC |
| Security (NSG) | Restricted inbound SSH (22), toggleable HTTP (80) / HTTPS (443) and optional direct app port |
| Linux VM | Ubuntu 24.04 LTS default (`os_image` configurable), SSH key auth only, SystemAssigned Managed Identity, 30 GB `Standard_LRS` OS disk, cloud-init (Docker + optional 2 GB swap) |
| Registry Access | Optional `AcrPull` assignment on the shared [`foundation/`](../foundation/README.md) ACR (`enable_acr = true`) |
| Operations & Budget | Optional daily auto-shutdown schedule (`enable_auto_shutdown`); optional Resource Group Consumption Budget (`enable_budget = true`) |

## Prerequisites

- Terraform `>= 1.5`, Azure CLI (`az login`), GNU `make`, `jq`, and an SSH key pair (e.g., `~/.ssh/id_ed25519.pub`)
- [`bootstrap/`](../bootstrap/README.md) applied with a state container for this stack
- [`foundation/`](../foundation/README.md) applied if `enable_acr = true`
- Permissions to create Resource Groups, VNet/NSG/Public IP/VM, Role Assignments (if `enable_acr = true`), and Budgets

## Configuration

```bash
cd basic-vm
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=../bootstrap/terraform output -json backend_env \
  | jq -er '."<basic-vm-container-name>"' \
  > .env.backend
```

Key variables in `terraform/terraform.tfvars`:

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `subscription_id` | Yes | — | Target Azure subscription ID |
| `location` | No | `germanywestcentral` | Azure region |
| `name_prefix` / `name_component` | No | `MYORG` / `BASICVM` | Identifiers used to derive resource names |
| `ssh_allowed_source_prefixes` | Yes | — | Allowed source CIDRs for SSH (e.g., `["<your-ip>/32"]`) |
| `ssh_public_key` | Yes | — | OpenSSH public key string |
| `vm_size` | No | `Standard_B1ms` | Azure VM SKU (on Visual Studio Enterprise subscriptions B-series may be restricted; switch e.g. to `Standard_D2als_v7`) |
| `admin_username` | No | `azureuser` | Linux admin username |
| `public_ip_domain_name_label` | No | `null` | Optional DNS label (`<label>.<location>.cloudapp.azure.com`) |
| `allow_http` / `allow_https` | No | `true` | Toggle inbound ports 80/443 (set `false` for non-web workloads) |
| `enable_acr` | No | `true` | Grant VM Managed Identity `AcrPull` on the Foundation ACR |
| `enable_auto_shutdown` | No | `false` | Enable daily VM auto-shutdown (`auto_shutdown_time` / `timezone`) |
| `budget_amount` / `budget_start_date` / `budget_notification_emails` | No / Conditional | `45` / `null` / `[]` | `budget_start_date` and emails are required when `enable_budget = true` |

## Quick Start

### 1. Provision Infrastructure

```bash
make azure-login
make prepare
make apply
make cloud-init-wait
```

### 2. Deploy a Docker Compose Workload (Optional)

The `app/` folder holds a sample Docker Compose + Caddy profile (`compose.yaml`, `Caddyfile`, `deploy.sh`, `config.mk`):

```bash
cp app/.env.example app/.env
chmod 600 app/.env
# Edit app/.env (APP_IMAGE, SITE_ADDRESS, app secrets)

make deploy
make logs
```

For HTTPS via Caddy, point a DNS `A` record to `terraform -chdir=terraform output -raw vm_public_ip` (or use the `vm_fqdn` output) and ensure ports 80/443 are open.

### Operations

| Command | Description |
| --- | --- |
| `make ssh` | Open SSH session to the VM |
| `make logs` | Tail Docker Compose logs |
| `make stop-vm` / `make start-vm` | Deallocate / start the VM (stops compute billing; disk and Public IP still bill) |
| `make destroy` | Destroy all Terraform-managed resources |

## Documentation

- [Azure Linux Virtual Machines](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/)
- [Cloud-init Support for VMs in Azure](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/using-cloud-init)
- [Azure Network Security Groups](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-groups-overview)
- [Authenticate with ACR Using Managed Identity](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-authentication-managed-identity)
