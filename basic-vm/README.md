# terraform-azure-basic-vm

**Minimal, cost-optimized single Linux VM on Microsoft Azure with VNet, NSG, shared Foundation ACR access, €45 monthly budget guardrail, and cloud-init for Docker web workloads.**

## Overview

This stack provisions a lean Azure foundation to host 1–2 lightweight Dockerized web applications on a single 2 GB RAM Linux VM (`Standard_B1ms`).

The included application profile is the **Consulting Time Tracker Collaboration** backend (FastAPI + React SPA + PostgreSQL 17), fronted by Caddy. Cloud-init prepares the VM and Docker; `make deploy` separately transfers the application profile and starts the containers.

Resources follow the [repository naming convention](../README.md#resource-naming). With the default `project_name = "basic-vm"`, the Resource Group is `VSEDHRRGBASICVM001` and the subnet is `VSEDHRSNETBASICVM001`. The VM reads the shared registry's login server and resource ID from the `foundation` Terraform state; it does not create an ACR.

The shared ACR is outside the Basic-VM Resource Group. Its entry in the diagram is a dependency note, not a resource deployed here. The Foundation stack must be applied first so its remote-state outputs exist.

## Architecture

```
                        ┌─────────────────────────────────────────┐
                        │            Local PC (Make)              │
                        │  1. make azure-login / plan / apply     │
                        │  2. (external repo pushes image → ACR)  │
                        │  3. make deploy                         │
                        └───────────┬──────────────────┬──────────┘
                                    │                  │
                                    ▼                  ▼
                ┌──────────────────────────────────────────────────────────┐
                │            Resource Group: VSEDHRRGPBASICVM001           │
                │            Monthly Budget: €45 (Actual + Forecast)       │
                │                                                          │
                │  Dependency: Shared Foundation ACR (separate RG)      │  │
                │  VM SystemAssigned identity has AcrPull; no ACR here   │  │
                │                                                       │  │
                │  ┌─────────────────────────────────────────────────┐  │  │
                │  │  VNet (10.10.0.0/16)                            │  │  │
                │  │  └── Subnet: VSEDHRSNETBASICVM001 (10.10.1.0/24)│  │  │
                │  │      + NSG (22 restricted, 80/443 open)         │  │  │
                │  │                                                 │  │  │
                │  │      ┌───────────────────────────────────────┐  │  │  │
                │  │      │ Linux VM (Standard_B1ms, 1 vCPU, 2GB) │──┘  │  │
                │  │      │ Public IP (Standard Static + FQDN)    │     │  │
                │  │      │ OS Disk: 30 GB Standard_LRS + 2GB swap│     │  │
                │  │      │                                       │     │  │
                │  │      │ Docker Compose (/opt/apps/ctt-collab):│     │  │
                │  │      │  • caddy:2-alpine  (:80/:443, TLS)    │     │  │
                │  │      │  • api (FastAPI + SPA, :8000 internal)│     │  │
                │  │      │  • db  (postgres:17-alpine, pgdata)   │     │  │
                │  │      └───────────────────────────────────────┘     │  │
                │  └─────────────────────────────────────────────────┘  │  │
                └───────────────────────────────────────────────────────┘  │
```

### Design Decisions

| Decision | Rationale |
|---|---|
| **`Standard_B1ms` (1 vCPU, 2 GiB RAM)** | Cheapest burstable 2 GB RAM SKU (~€13–16/month); sufficient for 1–2 lightweight Docker web apps + PostgreSQL |
| **2 GB Swapfile via cloud-init** | Protects the 2 GB RAM VM against OOM kills during image pulls or Alembic migrations |
| **`Standard_LRS` OS Disk (30 GB)** | Lowest storage cost (~€1.50/month); upgradeable to `StandardSSD_LRS` via variable |
| **Static `Standard` Public IP + optional Azure DNS label** | Basic SKU Public IPs are retired; optional `public_ip_domain_name_label` gives `<label>.<region>.cloudapp.azure.com` for free Let's Encrypt HTTPS via Caddy without buying a domain |
| **NSG instead of Azure Firewall / App Gateway** | Zero cost; SSH (22) restricted to your IP, HTTP/HTTPS (80/443) open to Caddy |
| **Foundation ACR + SystemAssigned Managed Identity (`AcrPull`)** | Shared registry; cloud-init receives its endpoint from Foundation state, and the VM has pull-only access without static credentials |
| **Caddy Reverse Proxy** | Automatic TLS (Let's Encrypt) and clean path to host a second Docker web app on the same VM later |
| **Resource Group Budget (€45/month)** | Alerts at 50%, 80%, 100% actual spend and 100% forecasted spend |

## Repository Structure

```
basic-vm/
├── README.md
├── Makefile                           # Wrapper for Azure login, Terraform & VM deploy steps
├── app/
│   ├── config.mk                      # Local profile and remote directory
│   ├── compose.yaml                   # Application services and restart policies
│   ├── Caddyfile                      # Application reverse proxy
│   ├── .env.example                   # Copy to .env and configure locally
│   └── deploy.sh                      # Profile-specific deployment
└── terraform/
    ├── versions.tf                    # Terraform & azurerm (~> 4.0) provider config
    ├── variables.tf                   # Fully variabilized inputs with validations
    ├── locals.tf                      # Resource naming and derived values
    ├── main.tf                        # RG, VNet, Subnet, NSG, Public IP, NIC, Linux VM, optional auto-shutdown
    ├── foundation_acr.tf              # Optional Foundation state reference + VM AcrPull role assignment
    ├── budget.tf                      # Monthly Consumption Budget (€45 default)
    ├── outputs.tf                     # Public IP, SSH and shared ACR details
    ├── terraform.tfvars.example       # Template for local configuration
    └── templates/
        └── cloud-init.yaml.tftpl      # Swap, Docker and ACR IMDS login
```

## Prerequisites

- Azure subscription & [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/)
- [Terraform](https://developer.hashicorp.com/terraform) `>= 1.5`
- GNU `make`
- SSH key pair (e.g. `~/.ssh/id_ed25519.pub`)
- Docker CLI and daemon for pushing the application image after the ACR is provisioned
- Foundation stack applied with the shared ACR and its remote-state container available

## Quick Start (via Make)

All commands are run from `basic-vm/`. Run `make help` to list all available targets.

### 1. Configure Remote State & Variables

Provision the shared remote state Storage Account once via [`../bootstrap/`](../bootstrap/README.md), then export its backend settings into `basic-vm/.env.backend` (auto-loaded by the `Makefile`, ignored by Git):

```bash
cd basic-vm
terraform -chdir=../bootstrap/terraform output -raw basic_vm_backend_env > .env.backend
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

*(Alternatively, pass `STATE_STORAGE_ACCOUNT=<name>` on the CLI or set it directly in `Makefile`.)*

Apply the [`foundation` stack](../foundation/README.md) first so the shared ACR and its remote state outputs exist. `basic-vm` reads the Foundation state from the same Storage Account; the Makefile defaults to container `vsedhrcntfdn001` and key `foundation.tfstate`.

Edit `terraform/terraform.tfvars` (excluded from Git via `.gitignore`):

- `subscription_id`: your Azure subscription ID (`az account show --query id -o tsv`)
- `ssh_allowed_source_prefixes`: your current public IP (`["$(curl -s ifconfig.me)/32"]`)
- `ssh_public_key`: contents of your `~/.ssh/id_ed25519.pub`
- `enable_acr`: `true` to grant the VM's system-assigned identity pull access to the Foundation ACR
- `budget_notification_emails`: your email address for €45 budget alerts

If migrating from the previous configuration, remove the old application fields from `terraform/terraform.tfvars` after transferring their values to `app/.env`. They are no longer Terraform inputs. Keep infrastructure inputs such as `app_port` when using the optional direct NSG rule. Do not copy secrets into Git or share them in logs.

### 2. Login & Provision Azure Infrastructure

```bash
make azure-login
make prepare          # fmt -> init -> validate -> plan
make apply            # applies the saved plan after confirmation
make cloud-init-wait  # waits until VM setup and Docker installation complete
make ssh              # optional: connect before application deployment
```

The VM is accessible over SSH using the configured key from an allowed source IP. No application, database, or Caddy container is started by cloud-init. When `enable_acr = true`, Terraform reads the Foundation registry endpoint, assigns `AcrPull` to the VM identity, and passes the endpoint to cloud-init. The deployment script exchanges a short-lived Managed Identity token for an ACR pull token when needed.

### 3. Push the Application Image

Build the image in the application repository, then authenticate and push it using the registry's login server:

```bash
az acr login --name "$(terraform -chdir=terraform output -raw acr_name)"
terraform -chdir=terraform output -raw acr_login_server
docker tag LOCAL_IMAGE:TAG REGISTRY.azurecr.io/ctt-collaboration:latest
docker push REGISTRY.azurecr.io/ctt-collaboration:latest
```

Replace `LOCAL_IMAGE:TAG` and `REGISTRY.azurecr.io` with your image and login server. The Foundation stack grants `AcrPush` to the identity that applied it; grant `AcrPush` to another publisher explicitly. The VM receives only `AcrPull`. If Foundation later uses ABAC repository permissions, use the corresponding repository-reader/writer roles instead.

### 4. Deploy the Application

Before the first deployment, create the ignored configuration and fill in the image, domain, and secrets:

```bash
cp app/.env.example app/.env
chmod 600 app/.env
```

Set `APP_IMAGE` to the pushed image, `SITE_ADDRESS` to the full domain, and replace every `CHANGE_ME` value and the admin password hash. Use a URL-safe `POSTGRES_PASSWORD` containing only letters, digits, `_`, or `-`; Compose uses it to construct `DATABASE_URL`. Set a random `SECRET_KEY` of at least 32 characters. Keep the Argon2 hash in single quotes so Compose preserves its `$` characters. Set `COOKIE_SECURE=false` only when intentionally using HTTP (`SITE_ADDRESS=:80`).

Once the container image has been pushed and `app/.env` is configured:

```bash
make deploy           # uploads the profile, logs into ACR, pulls and starts Compose
make logs             # optional: tail container logs
```

### Custom Domain & HTTPS

1. Set `SITE_ADDRESS=app.example.com` in `app/.env`. To use the optional Azure FQDN instead, set `SITE_ADDRESS` to the `vm_fqdn` output.
2. After provisioning, get the VM's public IPv4 address with `terraform -chdir=terraform output -raw vm_public_ip`. At your DNS provider, create an **A record**: host `app` (for `app.example.com`), value `<VM public IP>`. Allow time for DNS propagation.
3. Ensure TCP ports **80 and 443** are reachable from the internet. Caddy automatically obtains and renews a public TLS certificate via ACME, redirects HTTP to HTTPS, and forwards requests for `app.example.com` to the application. No manual certificate installation is needed.

Apply changes to `app/.env`, `compose.yaml`, or `Caddyfile` with `make deploy`; they do not change VM custom data or require a Terraform apply.

### Updating the Application Later

After changing the profile or pushing a new image, run `make deploy`. It transfers the entire `app/` directory to the directory configured in `app/config.mk` and executes its `deploy.sh`. Replace those profile files for a different application; do not keep unrelated secrets in that directory. The CTT profile runs Alembic migrations on container startup.

### Stop and Start the VM

Run from `basic-vm/`. Deallocate the VM to stop compute charges without deleting its Resource Group:

```bash
make stop-vm
```

Start the VM again:

```bash
make start-vm
```

The static Public IP remains assigned while the Public IP resource exists. Disk and Public IP charges continue while the VM is deallocated. The shared ACR continues billing independently in the Foundation Resource Group. After the first successful deployment, Docker restarts previously running containers on VM startup using `restart: unless-stopped`; manually stopped containers remain stopped.

## Key Variables

| Variable | Default | Description |
|---|---|---|
| `location` | `germanywestcentral` | Azure region |
| `vm_size` | `Standard_B1ms` | 1 vCPU, 2 GiB RAM burstable VM |
| `os_disk_storage_account_type` | `Standard_LRS` | Cheapest managed disk (`StandardSSD_LRS` optional) |
| `ssh_public_key` | *(required)* | OpenSSH public key injected into VM |
| `ssh_allowed_source_prefixes` | *(required)* | Allowed CIDRs for SSH (port 22) |
| `public_ip_domain_name_label` | `null` | Optional Azure FQDN, selectable as `SITE_ADDRESS` in `app/.env` |
| `enable_acr` | `true` | Read the shared Foundation ACR and grant the VM `AcrPull` |
| `enable_budget` | `true` | Provision monthly Consumption Budget |
| `budget_amount` | `45` | Monthly budget limit (€45 on EUR subscriptions) |
| `enable_auto_shutdown` | `false` | Optional daily VM auto-shutdown schedule |

## Cost Estimate

| Resource | Estimated Monthly Cost | Notes |
|---|---|---|
| **Linux VM** (`Standard_B1ms`, 24/7) | ~€13–€16 | 1 vCPU, 2 GiB RAM; lower if auto-shutdown enabled |
| **OS Disk** (30 GB `Standard_LRS`) | ~€1.50 | ~€2.50 with `StandardSSD_LRS` |
| **Public IP** (`Standard`, Static) | ~€3.00 | Required for direct ingress |
| **Foundation ACR** (`Basic`, shared) | ~€4.50 | Billed in the Foundation Resource Group; excluded from the Basic-VM Resource Group budget |
| **VNet, Subnet, NSG, Budget** | €0 | Free |
| **Combined Estimated Total** | **~€22–€25/month** | Includes the shared ACR; the Basic-VM budget covers only its own Resource Group |

## Security Notes

- **Never commit local `.env`, `terraform.tfvars`, state, or plan files:** The application `.env` contains secrets. Old Terraform files and historical state or plans may still contain previously supplied secrets.
- **Remote State:** Terraform state is stored in the `vsedhrcntbasicvm001` container by default. The Basic-VM stack also reads the Foundation state in `vsedhrcntfdn001`, both in the Azure Storage Account provisioned by [`bootstrap/`](../bootstrap/README.md), using Entra ID RBAC (`use_azuread_auth = true`, no static storage keys). For long-term production use, consider moving app secrets into Azure Key Vault.
- **SSH access:** Password authentication is disabled; keep `ssh_allowed_source_prefixes` restricted to your own IP (`/32`).
- **HTTPS & `COOKIE_SECURE`:** Set `SITE_ADDRESS` and `COOKIE_SECURE` consistently in `app/.env`. Caddy obtains certificates when the hostname resolves and ports 80/443 are reachable.

---

## License

Private project — not intended for redistribution.
