# app-container

Terraform stack that deploys a containerized web application on Azure Container Apps (Consumption, scale-to-zero) backed by a private PostgreSQL Flexible Server and the shared Foundation ACR.

## Infrastructure Overview

| Component | Configuration |
| --- | --- |
| Networking | VNet (`10.40.0.0/24`) with dedicated Container Apps `/27` subnet and PostgreSQL `/28` delegated subnet + Private DNS Zone |
| PostgreSQL Flexible Server | `B_Standard_B1ms`, PostgreSQL 17, 32 GiB `P4` storage, 7-day backup retention, private-only access, `CanNotDelete` resource lock |
| Container Apps | Workload Profiles environment (Consumption, named managed infrastructure RG), 0–1 replicas, 0.25 vCPU / 0.5 GiB, scale-to-zero, stream-only logs |
| Registry Access | User-Assigned Managed Identity with `AcrPull` on the shared [`foundation/`](../foundation/README.md) ACR |
| Budget | Resource Group Consumption Budgets on the app RG and the managed infrastructure RG (notifications only) |

## Prerequisites

- Terraform `>= 1.5`, Azure CLI (`az login`), Docker (for `make image-push`), GNU `make`, and `jq`
- [`bootstrap/`](../bootstrap/README.md) applied with a state container for this stack
- [`foundation/`](../foundation/README.md) applied (provides shared ACR outputs)
- Application source directory at `APP_SOURCE_DIR` (if building images locally via `make image-push`)
- Permissions to create Resource Groups, VNet/Subnets, Private DNS, PostgreSQL, Container Apps, Managed Identities, Role Assignments, Management Locks, and Budgets

## Configuration

```bash
cd app-container
cp .env.example .env
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=../bootstrap/terraform output -json backend_env \
  | jq -er '."<app-container-container-name>"' \
  > .env.backend
```

1. Edit `.env` (`IMAGE_NAME`, `IMAGE_TAG`, `APP_SOURCE_DIR`, backend values if not using `.env.backend`).
2. Edit `terraform/terraform.tfvars`:

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `subscription_id` | Yes | — | Target Azure subscription ID |
| `location` | No | `northeurope` | Azure region (pinned for typical Visual Studio Enterprise subscription B1ms/ACA limits) |
| `name_prefix` / `name_component` | No | `MYORG` / `APP` | Identifiers used to derive resource names in `locals.tf` |
| `postgresql_server_name` | No | `null` | Optional globally unique PostgreSQL server name override |
| `database_name` / `postgresql_administrator_login` | No | `appdb` / `pgadmin` | Application database and admin login |
| `app_secret_key` | Yes | — | Application secret key (`>= 32` chars, sensitive) |
| `admin_password_hash` | Yes | — | Argon2id password hash starting with `$argon2id$` (sensitive) |
| `extra_app_settings` / `extra_app_secrets` | No | `{}` | Optional extra container env vars and secrets |
| `vnet_address_space` / `*_subnet_address_prefixes` | No | `10.40.0.0/24` | VNet, ACA `/27`, and DB `/28` CIDRs |
| `container_name` / `container_cpu` / `container_memory` | No | `app` / `0.25` / `0.5Gi` | Container name and Consumption replica sizing |
| `container_app_min_replicas` / `max_replicas` / `cooldown_seconds` | No | `0` / `1` / `1800` | Scaling limits and scale-to-zero cooldown |
| `budget_amount` / `budget_start_date` / `budget_notification_emails` | No / Yes / Yes | `60` / — / — | Budget threshold, start date (UTC first-of-month), and alert recipients |

## Quick Start

```bash
make azure-login
make prepare
make apply
make image-push
make deploy
make url
```

`make apply` provisions the environment with a bootstrap image and internal ingress; `make deploy` switches to the pushed ACR image and enables external HTTPS ingress on port `8000` (ignored by Terraform lifecycle afterwards).

### Custom Domain & HTTPS

1. Run `make set-custom-url` and enter your subdomain (e.g., `app.example.com`). It prints the required `CNAME` and `asuid.<subdomain>` `TXT` records and checks DNS.
2. Create both records at your DNS provider and wait for propagation.
3. Re-run `make set-custom-url` to scale to 1 replica and bind an Azure-managed TLS certificate.

> Automatic managed-certificate renewal requires at least one running replica (`make scale-one`). When scaled to zero (`make scale-zero`), run `make renew-certificate` to renew manually.

### Operations

| Command | Description |
| --- | --- |
| `make deploy IMAGE_TAG=<tag>` | Release an existing ACR image tag |
| `make logs` | Stream live Container App logs |
| `make scale-one` / `make scale-zero` | Override `min_replicas` at runtime |
| `make destroy` | Destroy the Container App, environment, VNet, and PostgreSQL |

## Documentation

- [Azure Container Apps Overview](https://learn.microsoft.com/en-us/azure/container-apps/overview)
- [Networking in Azure Container Apps](https://learn.microsoft.com/en-us/azure/container-apps/networking)
- [Custom Domains and Managed Certificates in ACA](https://learn.microsoft.com/en-us/azure/container-apps/custom-domains-managed-certificates)
- [Azure Database for PostgreSQL Flexible Server — Private Access (VNet)](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-networking-vnet)
