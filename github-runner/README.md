# github-runner

> **Status: Concept** — No Terraform code is implemented in this folder yet.

Design concept for cost-optimized, ephemeral self-hosted GitHub Actions runners on Azure using scale-to-zero Container Apps Jobs (targeting €0 idle cost).

## Planned Infrastructure Overview

| Component | Planned Configuration |
| --- | --- |
| Container Apps Environment | Consumption plan (scale-to-zero, monthly free grant) |
| Container Apps Job | Event-driven KEDA `github-runner` scaler, ephemeral runners (1 job = 1 execution, `minExecutions = 0`) |
| Runner Image | Custom Ubuntu runner image hosted in GHCR (free) or shared [`foundation/`](../foundation/README.md) ACR |
| Identity & Secrets | User-Assigned Managed Identity + Azure Key Vault (RBAC) for GitHub App / fine-grained PAT credentials |
| Budget | Monthly Resource Group Consumption Budget with email alerts |
| Optional Fallback | Ephemeral Spot/B-series Linux VM for privileged Docker-in-Docker builds |

### Planned Architecture

```
                        ┌──────────────────────────────────┐
                        │             GitHub               │
                        │    (Repository / Organization)   │
                        │   Workflow job queued (labels)   │
                        └──────────────┬───────────────────┘
                                       │
                        KEDA GitHub Runner Scaler (poll)
                        or GitHub Webhook → Scale trigger
                                       │
                ┌──────────────────────┴───────────────────────────────────┐
                │                    Azure Subscription                    │
                │                                                          │
                │  ┌───────────────────────────────────────────────────┐   │
                │  │        Resource Group: VSEDHRRGGHRUNNER001        │   │
                │  │                                                   │   │
                │  │  ┌─────────────────────────────────────────────┐  │   │
                │  │  │  Azure Container Apps Environment           │  │   │
                │  │  │  (Consumption Plan — Scale-to-Zero)         │  │   │
                │  │  │                                             │  │   │
                │  │  │  ┌───────────────────────────────────────┐  │  │   │
                │  │  │  │  Container Apps Job (Event-Driven)    │  │  │   │
                │  │  │  │  • Ephemeral runner (1 job = 1 exec)  │  │  │   │
                │  │  │  │  • Scales 0 → N on queued jobs        │  │  │   │
                │  │  │  │  • User-Assigned Managed Identity     │  │  │   │
                │  │  │  └──────────────────┬────────────────────┘  │  │   │
                │  │  └─────────────────────┼───────────────────────┘  │   │
                │  │                        │                          │   │
                │  │         ┌──────────────┴──────────────┐           │   │
                │  │         ▼                             ▼           │   │
                │  │  ┌────────────────┐          ┌────────────────┐   │   │
                │  │  │ Azure Container│          │ Azure Key Vault│   │   │
                │  │  │ Registry (ACR) │          │ (GitHub PAT /  │   │   │
                │  │  │ Custom runner  │          │  App Private   │   │   │
                │  │  │ image (Basic)  │          │  Key)          │   │   │
                │  │  └────────────────┘          └────────────────┘   │   │
                │  │                                                   │   │
                │  │  ┌─────────────────────────────────────────────┐  │   │
                │  │  │  Azure Consumption Budget + Cost Alerts     │  │   │
                │  │  └─────────────────────────────────────────────┘  │   │
                │  └───────────────────────────────────────────────────┘   │
                │                                                          │
                │  Optional (Phase 3 — Privileged / Docker-in-Docker):     │
                │  ┌───────────────────────────────────────────────────┐   │
                │  │  Ephemeral Spot / B-series Linux VM + VNet + NSG  │   │
                │  │  (Outbound-only, no inbound ports, auto-shutdown) │   │
                │  └───────────────────────────────────────────────────┘   │
                └──────────────────────────────────────────────────────────┘
```

### Design Decisions

| Decision | Rationale |
|---|---|
| **Azure Container Apps Jobs (Consumption)** | True scale-to-zero; monthly free grant (180,000 vCPU-s, 360,000 GiB-s) covers typical personal CI usage at ~€0 compute cost |
| **Ephemeral runners (`--ephemeral`)** | Each job gets a clean environment and exits immediately; prevents state drift and credential leakage between runs |
| **No always-on VM by default** | Eliminates 24/7 idle compute and Public IP costs for sporadic CI workloads |
| **No VNet / NAT Gateway by default** | Keeps networking free; VNet integration only added if runners must reach private Azure resources |
| **No Azure Firewall / Bastion** | Unnecessary for outbound-only runners; runners initiate outbound HTTPS (443) to GitHub |
| **Managed Identity + Key Vault** | Avoids static Azure credentials; runner image pulls (`AcrPull`) and GitHub registration tokens are fetched securely |
| **Custom runner image in ACR (or GHCR)** | Pre-baked tools (Terraform, Azure CLI, Node, Python) cut job startup time; using GHCR can even eliminate ACR cost (~€4.50/month) |
| **Optional Spot/B-series VM (Phase 3)** | Escape hatch when workflows require privileged Docker-in-Docker (`docker build`) or heavy local caching |
| **Budget alerts** | Hard visibility on unexpected runaway loops or stuck jobs |


## Prerequisites (Once Implemented)

- Terraform `>= 1.5`, Azure CLI (`az login`), and an active Azure subscription
- [`bootstrap/`](../bootstrap/README.md) remote state container
- GitHub repository or organization with runner registration permissions (GitHub App or fine-grained PAT)

## Intended Workflow

1. Provision the runner infrastructure via `terraform init`, `plan`, and `apply`.
2. Target the self-hosted runner in GitHub Actions workflows via labels (e.g., `runs-on: [self-hosted, linux, x64, azure-aca]`).

## Documentation

- [Tutorial: Deploy Self-Hosted CI/CD Runners with Azure Container Apps Jobs](https://learn.microsoft.com/en-us/azure/container-apps/tutorial-ci-cd-runners-jobs)
- [Azure Container Apps Jobs Overview](https://learn.microsoft.com/en-us/azure/container-apps/jobs)
- [GitHub Docs: About Self-Hosted Runners](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners)
