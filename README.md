# azure-infrastructure-terraform

Personal Infrastructure as Code (Terraform) collection for cost-optimized workloads on Microsoft Azure.

## Projects

| Directory | Purpose | Status |
| --- | --- | --- |
| [`bootstrap/`](bootstrap/README.md) | Azure Storage Account (`Standard_LRS`, Entra ID RBAC, versioning) for Terraform remote state with one private container per project. | README + Terraform |
| [`basic-vm/`](basic-vm/README.md) | Minimal single Linux VM (2 GB RAM) with VNet, NSG, optional pull access to the shared Foundation ACR, €45 monthly Resource Group budget, and cloud-init for Docker web workloads. | README + Terraform |
| [`foundation/`](foundation/README.md) | Shared ACR Basic registry for container workloads, with a separate remote state. | Terraform |
| [`app-container/`](app-container/README.md) | North Europe Container Apps Consumption workload with private PostgreSQL Flexible Server connectivity. | Terraform + deployment workflow |
| [`app-service/`](app-service/README.md) | Alternative Linux B1 custom-container stack with private PostgreSQL, using the existing Foundation ACR. Separate test deployment by default. | Terraform + deployment workflow |
| [`github-runner/`](github-runner/README.md) | Cost-optimized self-hosted GitHub Actions runner setup on Azure (scale-to-zero Container Apps Jobs / optional VM). | README / Concept |
| [`n8n/`](n8n/README.md) | Hub-spoke network setup for n8n and an ephemeral DevTest VM. | README / Concept |

## Design Principles

- **Cost-first:** Built to stay well within low monthly budgets / Visual Studio Enterprise credits (B-series VMs, scale-to-zero where possible, NSGs instead of Azure Firewall, monthly budget alerts).
- **Self-contained stacks:** Each folder is an independent stack with its own documentation and (where implemented) Terraform configuration.
- **No secrets in Git:** Local `terraform.tfvars`, state files, and `.env` files are excluded via `.gitignore`.

## Resource Naming

Use `VSEDHR<RESOURCE><PURPOSE><NNN>` without separators: `VSE` identifies the subscription context, `DHR` the owner, followed by a resource abbreviation, an optional functional or technical purpose, and a three-digit counter starting at `001`. For example, `VSEDHRRGTFS001` is the Terraform state Resource Group. Choose concise, stable purpose identifiers such as `TFS`, `BASICVM`, `GHRUNNER`, or `N8N`.

| Abbreviation | Resource or identifier | Example |
| --- | --- | --- |
| `RG` | Resource Group | `VSEDHRRGTFS001` |
| `STA` | Storage Account | `vsedhrstatfs001` |
| `CNT` | Blob Container | `vsedhrcntbasicvm001` |
| `VNET` / `SNET` | Virtual Network / subnet | `VSEDHRVNETBASICVM001` / `VSEDHRSNETBASICVM001` |
| `NSG` / `NSR` | Network Security Group / security rule | `VSEDHRNSGBASICVM001` / `VSEDHRNSRBASICVMSSH001` |
| `PIP` / `NIC` / `IPC` | Public IP / network interface / IP configuration | `VSEDHRPIPBASICVM001` / `VSEDHRNICBASICVM001` / `VSEDHRIPCBASICVM001` |
| `VM` / `DSK` | Virtual Machine / managed disk | `VSEDHRVMBASICVM001` / `VSEDHRDSKBASICVMOS001` |
| `ACR` / `BUD` / `DNS` | Container Registry / budget / public IP DNS label | `vsedhracrbasicvm001` / `VSEDHRBUDBASICVM001` / `vsedhrdnsbasicvm001` |
| `LCK` | Resource lock | `VSEDHRLCKTFS001` |

Azure's [resource naming rules](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/resource-name-rules) take precedence over capitalization and length in this convention. Storage Accounts require lowercase letters and digits, 3–24 characters, and a globally unique name. Blob Containers require lowercase names, 3–63 characters, and are unique within their Storage Account. The ACR configuration in this repository uses lowercase alphanumeric names; registry names must be globally unique. Public IP DNS labels also use lowercase. Check availability before deployment and change the purpose or counter consistently if needed. Azure may return some resource names with different casing.

The `basic-vm` defaults derive `<PURPOSE>` from `project_name`, removing hyphens and converting it to uppercase; overrides remain available. Terraform workspace names, state blob keys, image names, and Azure-defined names are not Azure resource names governed by this convention.

**Existing deployments:** Renaming resources or state containers can cause replacement or disconnect a backend from its existing state. Review `terraform plan`, back up state, and plan any migration before applying; changing a name does not migrate state automatically. These examples do not check global name availability.

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform) `>= 1.5`
- [Azure CLI](https://learn.microsoft.com/en-us/cli/azure/) (`az login`)
- Active Azure subscription

## License

Private project — not intended for redistribution.
