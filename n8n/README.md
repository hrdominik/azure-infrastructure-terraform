# terraform-azure-n8n

**Terraform & Docker infrastructure for n8n and future self-hosted solutions on Azure — deployed in a minimal hub-spoke network on a Visual Studio Enterprise subscription.**

## Overview

This repository contains the Infrastructure as Code (Terraform) and container configuration (Docker) to deploy [n8n](https://n8n.io/) and other self-hosted services on Microsoft Azure. The setup is designed for cost efficiency on a free Azure subscription (Visual Studio Enterprise + GitHub), while following hub-spoke networking best practices inspired by enterprise landing zone patterns.

Planned resources should follow the [repository naming convention](../README.md#resource-naming), for example Resource Group `VSEDHRRGN8N001`, hub VNet `VSEDHRVNETHUB001`, and state container `vsedhrcntn8n001`.

## Planned Architecture

```
                        ┌──────────────────────────────────┐
                        │         External DNS             │
                        │    (Custom Domain, external)     │
                        │  A/CNAME → Public IP of n8n VM   │
                        └──────────────┬───────────────────┘
                                       │
                ┌──────────────────────────────────────────────────────────┐
                │                    Azure Subscription                    │
                │               (Visual Studio Enterprise)                 │
                │                                                          │
                │  ┌───────────────────────────────────────────────────┐   │
                │  │              HUB VNET (10.0.0.0/16)               │   │
                │  │  ┌─────────────────────────────────────────────┐  │   │
                │  │  │  Subnet: default (10.0.1.0/24)              │  │   │
                │  │  │  (reserved for shared services)             │  │   │
                │  │  └─────────────────────────────────────────────┘  │   │
                │  │                                                   │   │
                │  │  No Firewall · No VPN Gateway · NSG-based control │   │
                │  └─────────────────┬─────────────────┬───────────────┘   │
                │                    │                 │                   │
                │              VNet Peering       VNet Peering             │
                │                    │                 │                   │
                │  ┌─────────────────┴──────┐  ┌──────┴─────────────────┐  │
                │  │  SPOKE 1 (10.1.0.0/16) │  │  SPOKE 2 (10.2.0.0/16) │  │
                │  │  "Workloads"           │  │  "DevTest"             │  │
                │  │                        │  │                        │  │
                │  │  Subnet: 10.1.1.0/24   │  │  Subnet: 10.2.1.0/24   │  │
                │  │                        │  │                        │  │
                │  │  ┌──────────────────┐  │  │  ┌──────────────────┐  │  │
                │  │  │ VM (Linux)       │  │  │  │ VM (Win/Linux)   │  │  │
                │  │  │ Public IP + NSG  │  │  │  │ cloud-init or    │  │  │
                │  │  └──────────────────┘  │  │  │ custom-script    │  │  │
                │  │                        │  │  │ (config profile) │  │  │
                │  └────────────────────────┘  │  │                  │  │  │
                │                              │  │ Public IP + NSG  │  │  │
                │                              │  │ RDP + SSH access │  │  │
                │                              │  └──────────────────┘  │  │
                │                              │                        │  │
                │                              └────────────────────────┘  │
                │                                                          │
                └──────────────────────────────────────────────────────────┘
```

### Design Decisions

| Decision | Rationale |
|---|---|
| **No Azure Firewall** | ~€900/month — far exceeds free credits budget |
| **No VPN Gateway** | Not needed for public-facing services |
| **No Application Gateway** | Reverse proxy on VM (Caddy/Traefik) is sufficient and free |
| **NSGs instead of Firewall** | Zero cost, sufficient for simple ingress/egress rules |
| **Single VM with Docker** | Cost-effective, easy to manage, fits budget constraints |
| **B-series VM** | Burstable, cheapest option suitable for low-traffic workloads |
| **Hub-spoke topology** | Clean separation, extensible for future spokes/services |
| **Ephemeral DevTest VM** | Separate spoke, create/destroy on demand — only pay while running |
| **Config profiles for VM** | Swap OS (Win/Linux) and bootstrap scripts per use case on recreate |
| **External DNS** | Custom domain registered outside Azure, DNS records point to VM public IP |

## Repository Structure

```
terraform-azure-n8n/
├── README.md
├── Makefile                           # Convenience commands (apply, destroy, start, stop)
├── docker/
│   ├── docker-compose.yml             # n8n + reverse proxy + future services
│   ├── caddy/
│   │   └── Caddyfile                  # Reverse proxy & auto-TLS
│   └── n8n/
│       └── .env.example               # n8n environment template
├── terraform/
│   ├── main.tf                        # Root module, orchestrates all modules
│   ├── provider.tf                    # AzureRM provider & backend config
│   ├── variables.tf                   # Input variables
│   ├── outputs.tf                     # Outputs (VM IPs, FQDNs, etc.)
│   ├── tags.tf                        # Common tagging
│   ├── terraform.tfvars.example       # Example variable values
│   ├── modules/
│   │   ├── networking/                # Hub VNet, Spoke VNets, Peering, NSGs
│   │   ├── compute-n8n/               # n8n VM, NIC, Public IP, OS config
│   │   ├── compute-devtest/           # DevTest VM (Win/Linux), NIC, PIP, NSG
│   │   └── dns/                       # Azure DNS zone (optional)
│   └── scripts/
│       ├── cloud-init-n8n.yml         # n8n VM bootstrap: Docker + compose
│       └── devtest/                   # DevTest VM provisioning profiles
│           ├── cloud-init-python.yml  # Linux: Python dev environment
│           ├── cloud-init-docker.yml  # Linux: Docker + tools
│           ├── cloud-init-base.yml    # Linux: minimal base setup
│           ├── winsetup-python.ps1    # Windows: Python + pip + venv
│           ├── winsetup-dev.ps1       # Windows: VS Code, Git, Python, Node
│           └── winsetup-base.ps1      # Windows: minimal base + RDP hardening
└── configs/
    └── devtest-profiles.md            # Document available VM config profiles
```

## Tagging Convention

All resources follow a consistent tagging scheme:

```hcl
locals {
  common_tags = {
    "Environment"        = "Personal"
    "Function"           = "Self-hosted Services"
    "Service"            = "n8n Automation"
    "Owner(technical)"   = "dominik.hoehr"
    "Owner(operational)" = "dominik.hoehr"
    "ManagedBy"          = "Terraform"
    "Component"          = "<per-module>"   # Networking / Compute / DNS
  }
}
```

## Planned Components

### Phase 1 — Core Infrastructure
- [ ] Hub VNet + Spoke VNet with peering
- [ ] NSG rules (allow 80/443 inbound, SSH restricted)
- [ ] Linux VM (B-series) with public IP
- [ ] Cloud-init: Docker Engine + Docker Compose
- [ ] n8n container with persistent volume
- [ ] Reverse proxy (Caddy) with automatic Let's Encrypt TLS
- [ ] Custom domain DNS records pointing to VM

### Phase 2 — Hardening & Operations
- [ ] SSH key-based access only (no password auth)
- [ ] Auto-shutdown schedule for cost savings
- [ ] Backup via Azure Recovery Vault or snapshots
- [ ] Monitoring basics (VM metrics, alerts)
- [ ] Terraform remote state in Azure Storage Account

### Phase 3 — DevTest VM Spoke
- [ ] Spoke 2 VNet (10.2.0.0/16) + peering to hub
- [ ] Configurable VM: Windows or Linux via variable toggle
- [ ] Config profiles: cloud-init (Linux) / custom-script (Windows)
- [ ] NSG rules: allow RDP (3389) + SSH (22) restricted to own IP
- [ ] Public IP for direct access
- [ ] Makefile targets: `make devtest-create`, `devtest-destroy`, `devtest-start`, `devtest-stop`
- [ ] Auto-shutdown schedule for cost protection

### Phase 4 — Additional Services
- [ ] Additional self-hosted tools via Docker Compose
- [ ] Azure DNS Zone for full domain management (optional)
- [ ] Additional DevTest config profiles as needed

## Prerequisites

- Azure subscription (Visual Studio Enterprise)
- Terraform >= 1.5
- Azure CLI (`az login`)
- Custom domain with access to DNS management
- SSH key pair for VM access

## Usage

### Core Infrastructure & n8n

```bash
# Authenticate
az login

# Deploy infrastructure
cd terraform
terraform init
terraform plan -out=tfplan
terraform apply tfplan

# Deploy containers (after VM is ready)
ssh <vm-user>@<vm-public-ip>
cd /opt/n8n
docker compose up -d
```

### DevTest VM — Lifecycle Management

The DevTest VM is designed to be **ephemeral** — create it when you need it, destroy it when you're done. Pick an OS and a config profile to bootstrap the VM on creation.

```bash
# Create a Linux VM with Python profile
make devtest-create OS=linux PROFILE=python

# Create a Windows VM with dev tools profile
make devtest-create OS=windows PROFILE=dev

# Stop the VM (deallocated — no compute cost)
make devtest-stop

# Start the VM again
make devtest-start

# Destroy the VM entirely (NIC, PIP, disk — all removed)
make devtest-destroy

# Connect
ssh <devtest-user>@<devtest-public-ip>            # Linux
mstsc /v:<devtest-public-ip>                       # Windows (RDP)
```

Under the hood the Makefile calls `terraform apply` / `terraform destroy` with `-target` on the `compute-devtest` module and passes the selected profile as a variable:

```bash
# Terraform variables controlling the DevTest VM
devtest_enabled     = true          # Toggle VM creation
devtest_os          = "linux"       # "linux" or "windows"
devtest_size        = "Standard_B2s" # Burstable VM size
devtest_profile     = "python"      # Config profile name
devtest_admin_user  = "devadmin"    # Admin username
devtest_source_ip   = "<your-ip>"   # Restrict RDP/SSH to your IP
```

### Available Config Profiles

| Profile | OS | What's installed |
|---|---|---|
| `base` | Linux | SSH hardening, update, basic tools (curl, git, jq, htop) |
| `python` | Linux | Base + Python 3.x, pip, venv, common libs |
| `docker` | Linux | Base + Docker Engine, Docker Compose, ctop |
| `base` | Windows | RDP hardening, Windows Update, basic config |
| `python` | Windows | Base + Python 3.x, pip, virtualenv |
| `dev` | Windows | Base + VS Code, Git, Python, Node.js, Windows Terminal |

## Cost Estimate

| Resource | Estimated Monthly Cost | Notes |
|---|---|---|
| **n8n VM** (Standard_B1s/B2s) | €0–€35 | Always-on, covered by credits |
| **DevTest VM** (Standard_B2s) | €0 when deallocated | Only billed while running |
| Public IP — n8n (static) | ~€3 | Permanent |
| Public IP — DevTest (static) | ~€3 | Only while VM exists |
| Managed Disks (30 GB each) | ~€2–10 | DevTest disk deleted on destroy |
| VNet, Peering, NSG | Free | |
| **Total (n8n only)** | **~€5–€40/month** | |
| **Total (n8n + DevTest running)** | **~€10–€80/month** | |

> All costs are expected to stay within the Visual Studio Enterprise monthly Azure credit (€130).  
> The DevTest VM contributes €0 when destroyed or deallocated — create it only when needed.

---

## License

Private project — not intended for redistribution.
