# terraform-azure-basic-vm

**Minimal, cost-optimized single Linux VM on Microsoft Azure with VNet, NSG, Azure Container Registry (ACR), €45 monthly budget guardrail, and cloud-init for Docker web workloads.**

## Overview

This stack provisions a lean Azure foundation to host 1–2 lightweight Dockerized web applications on a single 2 GB RAM Linux VM (`Standard_B1ms`).

The first configured workload is the **Consulting Time Tracker Collaboration** backend (FastAPI + React SPA + PostgreSQL 17), fronted by Caddy as a reverse proxy with automatic HTTPS. Cloud-init prepares Docker, Compose, swap, and the application configuration; containers start only when you explicitly deploy.

Resources follow the [repository naming convention](../README.md#resource-naming). With the default `project_name = "basic-vm"`, the Resource Group is `VSEDHRRGBASICVM001` and the subnet is `VSEDHRSNETBASICVM001`. The example ACR name is `vsedhracrbasicvm001`; check global availability before use.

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
                │            Resource Group: VSEDHRRGBASICVM001            │
                │            Monthly Budget: €45 (Actual + Forecast)       │
                │                                                          │
                │  ┌───────────────────────┐   AcrPull (Managed Identity)  │
                │  │ Azure Container       │◄───────────────────────────┐  │
                │  │ Registry (Basic SKU)  │                            │  │
                │  └───────────────────────┘                            │  │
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
| **ACR Basic + SystemAssigned Managed Identity (`AcrPull`)** | No static registry passwords on the VM; lightweight `curl`+`jq` IMDS script (`acr-login.sh`) avoids installing 600 MB Azure CLI on the 2 GB VM |
| **Caddy Reverse Proxy** | Automatic TLS (Let's Encrypt) and clean path to host a second Docker web app on the same VM later |
| **Resource Group Budget (€45/month)** | Alerts at 50%, 80%, 100% actual spend and 100% forecasted spend |

## Repository Structure

```
basic-vm/
├── README.md
├── Makefile                           # Wrapper for Azure login, Terraform & VM deploy steps
└── terraform/
    ├── versions.tf                    # Terraform & azurerm (~> 4.0) provider config
    ├── variables.tf                   # Fully variabilized inputs with validations
    ├── locals.tf                      # Naming, tagging, Caddy/HTTPS & image resolution
    ├── main.tf                        # RG, VNet, Subnet, NSG, Public IP, NIC, Linux VM, optional auto-shutdown
    ├── acr.tf                         # Optional ACR (Basic) + AcrPull role assignment
    ├── budget.tf                      # Monthly Consumption Budget (€45 default)
    ├── outputs.tf                     # Public IP, SSH command, ACR, App URL, deploy command
    ├── terraform.tfvars.example       # Template for local configuration
    └── templates/
        └── cloud-init.yaml.tftpl      # Swap, Docker, ACR IMDS login, Caddyfile, Compose stack, deploy.sh
```

## Prerequisites

- Azure subscription & [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/)
- [Terraform](https://developer.hashicorp.com/terraform) `>= 1.5`
- GNU `make`
- SSH key pair (e.g. `~/.ssh/id_ed25519.pub`)
- Docker CLI and daemon for pushing the application image after the ACR is provisioned

The backend-free naming regression test uses a mock provider and requires Terraform `>= 1.7`:

```bash
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
```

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

Edit `terraform/terraform.tfvars` (excluded from Git via `.gitignore`):

- `subscription_id`: your Azure subscription ID (`az account show --query id -o tsv`)
- `ssh_allowed_source_prefixes`: your current public IP (`["$(curl -s ifconfig.me)/32"]`)
- `ssh_public_key`: contents of your `~/.ssh/id_ed25519.pub`
- `acr_name`: globally unique lowercase alphanumeric name (5–50 chars)
- `budget_notification_emails`: your email address for €45 budget alerts
- `postgres_password`, `app_secret_key`, `app_admin_password_hash`: production secrets for the Consulting Time Tracker backend

> **Tip (Argon2id hash):** Generate a fresh admin password hash locally:
> ```bash
> python3 -c "from argon2 import PasswordHasher; print(PasswordHasher().hash('YOUR_PASSWORD'))"
> ```
> Paste the raw `$argon2id$...` string directly into `terraform/terraform.tfvars` (no `$$` escaping needed).

### 2. Login & Provision Azure Infrastructure

```bash
make azure-login
make prepare          # fmt -> init -> validate -> plan
make apply            # applies the saved plan after confirmation
make cloud-init-wait  # waits until VM setup and Docker installation complete
make ssh              # optional: connect before application deployment
```

The VM is accessible over SSH using the configured key from an allowed source IP. No application, database, or Caddy container is started by cloud-init. Its managed identity receives `AcrPull`; the deployment script obtains a short-lived registry token when needed.

### 3. Push the Application Image

Build the image in the application repository, then authenticate and push it using the configured image reference:

```bash
az acr login --name "$(terraform -chdir=terraform output -raw acr_name)"
terraform -chdir=terraform output -raw app_image_full
docker tag LOCAL_IMAGE:TAG "$(terraform -chdir=terraform output -raw app_image_full)"
docker push "$(terraform -chdir=terraform output -raw app_image_full)"
```

Replace `LOCAL_IMAGE:TAG` with the locally built image. For a registry in **RBAC Registry Permissions** mode, an inherited subscription `Owner` role permits push. With **RBAC Registry + ABAC Repository Permissions**, `Owner` does not grant image access; assign `Container Registry Repository Writer` separately. The VM's `AcrPull` assignment is for RBAC-only mode; ABAC-enabled registries require `Container Registry Repository Reader` instead. See [ACR roles](https://learn.microsoft.com/en-us/azure/container-registry/container-registry-rbac-built-in-roles-directory-reference).

### 4. Deploy the Application

Once the container image has been pushed:

```bash
make deploy           # logs into ACR via Managed Identity, pulls image & starts Compose stack
make logs             # optional: tail container logs
```

### Custom Domain & HTTPS

1. Set `app_domain = "app.example.com"` in `terraform/terraform.tfvars` before provisioning. This takes precedence over the optional Azure FQDN.
2. After provisioning, get the VM's public IPv4 address with `terraform -chdir=terraform output -raw vm_public_ip`. At your DNS provider, create an **A record**: host `app` (for `app.example.com`), value `<VM public IP>`. Allow time for DNS propagation.
3. Ensure TCP ports **80 and 443** are reachable from the internet. Caddy automatically obtains and renews a public TLS certificate via ACME, redirects HTTP to HTTPS, and forwards requests for `app.example.com` to the application. No manual certificate installation is needed.

For an existing VM, review `make prepare` carefully before applying: changing `app_domain` changes cloud-init and may replace the VM.

### Updating the Application Later

After pushing a new image tag to ACR from the application repository, run `make deploy` to pull and restart the `api` container (Alembic migrations run automatically on container startup).

### Stop and Start the VM

Run from `basic-vm/`. Deallocate the VM to stop compute charges without deleting the Resource Group or ACR:

```bash
az vm deallocate \
    --resource-group "$(terraform -chdir=terraform output -raw resource_group_name)" \
    --name "$(terraform -chdir=terraform output -raw vm_name)"
```

Start the VM again:

```bash
az vm start \
    --resource-group "$(terraform -chdir=terraform output -raw resource_group_name)" \
    --name "$(terraform -chdir=terraform output -raw vm_name)"
```

The static Public IP remains assigned while the Public IP resource exists. Disk, Public IP, and ACR charges continue while the VM is deallocated.

## Key Variables

| Variable | Default | Description |
|---|---|---|
| `location` | `germanywestcentral` | Azure region |
| `vm_size` | `Standard_B1ms` | 1 vCPU, 2 GiB RAM burstable VM |
| `os_disk_storage_account_type` | `Standard_LRS` | Cheapest managed disk (`StandardSSD_LRS` optional) |
| `ssh_public_key` | *(required)* | OpenSSH public key injected into VM |
| `ssh_allowed_source_prefixes` | *(required)* | Allowed CIDRs for SSH (port 22) |
| `public_ip_domain_name_label` | `null` | Optional Azure FQDN for free HTTPS via Caddy |
| `enable_acr` | `true` | Provision ACR Basic + `AcrPull` Managed Identity |
| `enable_budget` | `true` | Provision monthly Consumption Budget |
| `budget_amount` | `45` | Monthly budget limit (€45 on EUR subscriptions) |
| `enable_auto_shutdown` | `false` | Optional daily VM auto-shutdown schedule |

## Cost Estimate

| Resource | Estimated Monthly Cost | Notes |
|---|---|---|
| **Linux VM** (`Standard_B1ms`, 24/7) | ~€13–€16 | 1 vCPU, 2 GiB RAM; lower if auto-shutdown enabled |
| **OS Disk** (30 GB `Standard_LRS`) | ~€1.50 | ~€2.50 with `StandardSSD_LRS` |
| **Public IP** (`Standard`, Static) | ~€3.00 | Required for direct ingress |
| **Azure Container Registry** (`Basic`) | ~€4.50 | Includes 10 GiB storage; set `enable_acr = false` if using GHCR |
| **VNet, Subnet, NSG, Budget** | €0 | Free |
| **Estimated Total** | **~€22–€25/month** | Comfortably below the **€45/month** budget guardrail |

## Security Notes

- **Never commit `terraform.tfvars` or `terraform.tfstate`:** They contain `postgres_password`, `app_secret_key`, and `app_admin_password_hash`. Both are excluded in `.gitignore`.
- **Remote State:** Terraform state is stored in the `vsedhrcntbasicvm001` container by default, in the Azure Storage Account provisioned by [`bootstrap/`](../bootstrap/README.md), using Entra ID RBAC (`use_azuread_auth = true`, no static storage keys). For long-term production use, consider moving app secrets into Azure Key Vault.
- **SSH access:** Password authentication is disabled; keep `ssh_allowed_source_prefixes` restricted to your own IP (`/32`).
- **HTTPS & `COOKIE_SECURE`:** When `app_domain` or `public_ip_domain_name_label` is set, Caddy automatically provisions Let's Encrypt TLS and Terraform sets `COOKIE_SECURE=true`.

---

## License

Private project — not intended for redistribution.
