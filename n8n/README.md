# n8n

> **Status: Concept** — No Terraform code is implemented in this folder yet.

Design concept for hosting [n8n](https://n8n.io/) and an optional ephemeral DevTest VM inside a cost-minimal hub-spoke network on Azure (NSG-based segmentation without Azure Firewall or VPN Gateway).

## Planned Infrastructure Overview

| Component | Planned Configuration |
| --- | --- |
| Hub VNet | Shared central VNet (`10.0.0.0/16`), NSG-based controls, peered to workload spokes |
| Spoke 1 — Workloads | VNet (`10.1.0.0/16`), Linux VM with Docker Compose (n8n + Caddy auto-TLS), static Public IP, NSG (80/443 public, SSH restricted) |
| Spoke 2 — DevTest (Optional) | VNet (`10.2.0.0/16`), ephemeral Linux/Windows VM bootstrapped via cloud-init or custom script, created/destroyed on demand |
| DNS | External custom domain pointing via `A` / `CNAME` record to the workload Public IP |

### Planned Architecture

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

## Prerequisites (Once Implemented)

- Terraform `>= 1.5`, Azure CLI (`az login`), and an active Azure subscription
- [`bootstrap/`](../bootstrap/README.md) remote state container
- SSH key pair and a custom domain for HTTPS

## Intended Workflow

1. Provision hub-spoke networking and the n8n VM via Terraform (`init`, `plan`, `apply`).
2. Start n8n and Caddy on the VM via Docker Compose (`docker compose up -d`).
3. Create/destroy the optional DevTest VM on demand with a variable toggle (`devtest_enabled`) and auto-shutdown schedule.

## Documentation

- [Hub-Spoke Network Topology in Azure](https://learn.microsoft.com/en-us/azure/architecture/networking/architecture/hub-spoke)
- [Azure Virtual Network Peering](https://learn.microsoft.com/en-us/azure/virtual-network/virtual-network-peering-overview)
- [Azure Linux Virtual Machines](https://learn.microsoft.com/en-us/azure/virtual-machines/linux/)
- [n8n Self-Hosting Documentation](https://docs.n8n.io/hosting/)
