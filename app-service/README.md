# app-service

Terraform stack that deploys a custom-container web application on Azure App Service (Linux) backed by a private PostgreSQL Flexible Server and the shared Foundation ACR. Supports single-region deployment as well as optional split-region deployment (`app_location != location`) with automatic Global VNet Peering.

## Infrastructure Overview

| Component | Configuration |
| --- | --- |
| Networking (Primary VNet) | VNet in `location` with PostgreSQL `/28` delegated subnet + Private DNS Zone |
| Optional Split-Region Networking | Created automatically only when `app_location != location`: second App VNet (`app_vnet_address_space`), bidirectional Global VNet Peering, and second Private DNS VNet Link |
| PostgreSQL Flexible Server | `B_Standard_B1ms`, PostgreSQL 17, 32 GiB `P4` storage, 7-day backup retention, private-only access, `CanNotDelete` resource lock |
| App Service | Linux Plan (`B1` default, Always On), Web App with regional VNet Integration (`/26` subnet), HTTPS-only, TLS 1.2, FTP/basic-auth disabled, `/api/v1/health` probe, container on port `8000` |
| Registry Access | User-Assigned Managed Identity with `AcrPull` on the shared [`foundation/`](../foundation/README.md) ACR |
| Budget | Resource Group Consumption Budget covering App Service and PostgreSQL (notifications only) |

## Prerequisites

- Terraform `>= 1.5`, Azure CLI (`az login`), GNU `make`, and `jq` (Docker only needed for optional `make image-push`)
- [`bootstrap/`](../bootstrap/README.md) applied with a state container for this stack
- [`foundation/`](../foundation/README.md) applied with the container image already pushed to the Foundation ACR
- Permissions to create Resource Groups, VNet/Subnets/Peerings, Private DNS, PostgreSQL, App Service Plans/Web Apps, Managed Identities, Role Assignments, Management Locks, and Budgets

## Configuration

```bash
cd app-service
cp .env.example .env
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=../bootstrap/terraform output -json backend_env \
  | jq -er '."<app-service-container-name>"' \
  > .env.backend
```

1. Edit `.env` (`IMAGE_NAME`, `IMAGE_TAG`, `APP_SOURCE_DIR`, backend values if not using `.env.backend`).
2. Edit `terraform/terraform.tfvars`:

| Variable | Required | Default | Description |
| --- | --- | --- | --- |
| `subscription_id` | Yes | — | Target Azure subscription ID |
| `location` | No | `northeurope` | Azure region for RG, DB VNet, PostgreSQL, and Managed Identity (pinned for typical Visual Studio Enterprise B1ms limits) |
| `app_location` | No | `germanywestcentral` | Region for App Service (set equal to `location` or `null` to reuse the DB VNet without Global VNet Peering) |
| `name_prefix` / `name_component` | No | `MYORG` / `APPSERV` | Identifiers used to derive resource names in `locals.tf` |
| `app_service_name` | No | `null` | Optional globally unique Web App name override (lowercase) |
| `app_service_sku_name` | No | `B1` | Linux App Service Plan SKU (`B1`–`B3`, `S1`–`S3`) |
| `container_image_repository` / `container_image_tag` | No / Yes | `app` / — | Existing image repository and tag in Foundation ACR |
| `app_port` / `app_health_check_path` | No | `8000` / `/api/v1/health` | Container listening port and health/warmup endpoint |
| `extra_app_settings` / `extra_app_secrets` | No | `{}` | Optional extra Web App settings and secrets |
| `postgresql_server_name` / `postgresql_private_dns_zone_name` | No | `null` | Optional globally unique PostgreSQL / Private DNS overrides |
| `database_name` / `postgresql_administrator_login` | No | `appdb` / `pgadmin` | Application database and admin login |
| `app_secret_key` / `admin_password_hash` | Yes | — | App secret (`>= 32` chars) and Argon2id hash (both sensitive) |
| `vnet_address_space` / `db_subnet_address_prefixes` | No | `10.40.0.0/24` / `10.40.0.32/28` | Primary VNet and PostgreSQL subnet CIDRs |
| `app_vnet_address_space` / `app_service_subnet_address_prefixes` | No | `10.41.0.0/24` / `10.41.0.0/26` | App Service VNet (split-region only, must not overlap `vnet_address_space`) and `/26` integration subnet |
| `budget_amount` / `budget_start_date` / `budget_notification_emails` | No / Yes / Yes | `60` / — / — | Budget threshold, start date (UTC first-of-month), and alert recipients |

## Quick Start

```bash
make azure-login
make prepare
make apply
make url
```

`make apply` pulls and starts the configured ACR image directly. Verify health at `https://<default-host>/api/v1/health`.

### Custom Domain & HTTPS

1. Run `make set-custom-url` and enter your subdomain (e.g., `app.example.com`). It prints the required `CNAME` and `asuid.<subdomain>` `TXT` records and verifies DNS.
2. Create both records at your DNS provider and wait for propagation.
3. Re-run `make set-custom-url` to bind the hostname and create a free App Service Managed Certificate (auto-renewed by Azure).

### Operations

| Command | Description |
| --- | --- |
| `make deploy IMAGE_TAG=<tag>` | Update the Web App container to an existing ACR tag (ignored by Terraform lifecycle) |
| `make image-push IMAGE_TAG=<tag>` | Optional local Docker build & push to Foundation ACR |
| `make logs` | Stream App Service container logs |
| `make start` / `make stop` / `make restart` | Control the Web App (note: App Service Plan continues billing while stopped) |
| `make destroy` | Destroy App Service, VNet(s), and PostgreSQL |

## Documentation

- [Azure App Service Custom Containers (Linux)](https://learn.microsoft.com/en-us/azure/app-service/configure-custom-container?pivots=container-linux)
- [Integrate Your App with an Azure Virtual Network](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration)
- [Azure Virtual Network Peering](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-network-peering-overview)
- [Add a Free Managed Certificate in App Service](https://learn.microsoft.com/en-us/azure/app-service/configure-ssl-certificate#create-a-free-managed-certificate)
- [Azure Database for PostgreSQL Flexible Server — Private Access (VNet)](https://learn.microsoft.com/en-us/azure/postgresql/flexible-server/concepts-networking-vnet)
