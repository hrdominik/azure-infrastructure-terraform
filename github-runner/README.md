# terraform-azure-github-runner

**Cost-optimized self-hosted GitHub Actions runners on Microsoft Azure — designed for scale-to-zero execution on a Visual Studio Enterprise or low-budget subscription.**

## Overview

This directory describes a minimal, cost-optimized Infrastructure as Code (Terraform) setup to run self-hosted [GitHub Actions runners](https://docs.github.com/en/actions/hosting-your-own-runners) on Microsoft Azure.

The primary goal is **€0 idle cost**: runners should only consume compute while a workflow job is actually running, and terminate cleanly after each job (ephemeral runners). For workloads that require privileged Docker builds (Docker-in-Docker) or persistent local caches, an optional ephemeral Spot/B-series VM profile is included as a later phase.

Planned resources should follow the [repository naming convention](../README.md#resource-naming), for example Resource Group `VSEDHRRGGHRUNNER001` and state container `vsedhrcntghrunner001`.

## Planned Architecture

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

## Planned Repository Structure

```
github-runner/
├── README.md
├── docker/
│   ├── Dockerfile                     # Custom GitHub Actions runner image (ubuntu + tools)
│   └── start.sh                       # Fetches short-lived registration token & starts ephemeral runner
└── terraform/
    ├── main.tf                        # Root module orchestration
    ├── providers.tf                   # AzureRM provider & backend config
    ├── variables.tf                   # Input variables (GitHub repo/org, scaling limits, budget)
    ├── outputs.tf                     # Outputs (Container App Job, Managed Identity, ACR)
    ├── tags.tf                        # Common tagging
    ├── terraform.tfvars.example       # Example variable values
    └── modules/
        ├── runner-aca/                # Container Apps Environment, Event-Driven Job, KEDA scaler
        ├── registry/                  # Optional ACR Basic (or omit if using GHCR)
        ├── security/                  # User-Assigned Managed Identity, Key Vault, RBAC
        └── budget/                    # Monthly Consumption Budget & alert rules
```

## Tagging Convention

Consistent with the repository tagging scheme:

```hcl
locals {
  common_tags = {
    "Environment"        = "Personal"
    "Function"           = "CI/CD"
    "Service"            = "GitHub Actions Runner"
    "Owner(technical)"   = "dominik.hoehr"
    "Owner(operational)" = "dominik.hoehr"
    "ManagedBy"          = "Terraform"
    "Component"          = "<per-module>"   # Compute / Registry / Security / Governance
  }
}
```

## Planned Components

### Phase 1 — Core Scale-to-Zero Runner (ACA Jobs)
- [ ] Resource Group + User-Assigned Managed Identity
- [ ] Custom ephemeral runner Docker image (published to GHCR or ACR Basic)
- [ ] Azure Container Apps Environment (Consumption) + Log Analytics (minimal retention, 30 days)
- [ ] Container Apps Job with KEDA `github-runner` event scaler (`minExecutions = 0`, `maxExecutions = 2`)
- [ ] Secret handling for GitHub Personal Access Token (fine-grained) or GitHub App credentials
- [ ] Monthly Azure Consumption Budget with email alerts

### Phase 2 — Security & Hardening
- [ ] Migrate from PAT to GitHub App authentication (short-lived installation tokens)
- [ ] Store GitHub credentials in Azure Key Vault (RBAC authorization)
- [ ] Restrict runner registration to specific repositories (avoid broad org-level runners on public repos)
- [ ] Limit `replicaTimeout` (e.g. 30 min) and `maxExecutions` to cap runaway job costs

### Phase 3 — Optional VM Runner (Docker-in-Docker / Heavy Builds)
- [ ] Optional Terraform toggle (`enable_vm_runner = false`)
- [ ] Outbound-only VNet + NSG (no inbound ports; SSH only on demand or via restricted IP)
- [ ] Spot or `Standard_B2s` Linux VM with cloud-init (Docker + Actions Runner) and auto-shutdown schedule

## Prerequisites

- Azure subscription (Visual Studio Enterprise or Pay-As-You-Go)
- Terraform `>= 1.5`
- Azure CLI (`az login`)
- GitHub repository (or organization) with permission to register self-hosted runners
- Fine-grained GitHub PAT (`Administration: Read & Write` on target repo) or GitHub App

## Planned Usage

```bash
# Authenticate
az login

# Deploy runner infrastructure
cd github-runner/terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars (subscription_id, github_owner, github_repo, etc.)

terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

In a GitHub Actions workflow, target the self-hosted runner via labels:

```yaml
jobs:
  build:
    runs-on: [self-hosted, linux, x64, azure-aca]
    steps:
      - uses: actions/checkout@v4
      - run: echo "Running on Azure Container Apps Job"
```

## Cost Estimate

| Resource | Estimated Monthly Cost | Notes |
|---|---|---|
| **Container Apps Jobs** (Consumption) | **€0** (typical) | Free grant: 180k vCPU-s & 360k GiB-s/month (~50h on 1 vCPU / 2 GiB free) |
| **Log Analytics** (30-day retention) | €0–€2 | Pay-per-GB ingested; minimal for personal CI |
| **Azure Key Vault** (Standard) | ~€0.03 | Per 10,000 secret operations |
| **Container Registry** (GHCR vs. ACR Basic) | **€0** (GHCR) / **~€4.50** (ACR Basic) | Use GHCR for public/free private images to avoid ACR cost |
| **Azure Consumption Budget** | Free | |
| **Total (ACA + GHCR)** | **~€0–€2/month** | Scales to €0 when idle |
| **Total (ACA + ACR Basic)** | **~€5–€7/month** | If private Azure-native registry is preferred |
| *Optional Phase 3: Spot/B-series VM* | *~€5–€20/month* | *Only if enabled; depends on active hours & OS disk* |

> **Cost-saving tip:** Hosting the custom runner image on GitHub Container Registry (`ghcr.io`) instead of Azure Container Registry saves ~€4.50/month while keeping the entire setup inside GitHub + Azure ACA free tier.

---

## License

Private project — not intended for redistribution.
