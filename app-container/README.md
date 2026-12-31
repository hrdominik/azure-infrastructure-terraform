# Consulting Time Tracker Collaboration on Azure Container Apps

This stack deploys the Collaboration API and its PostgreSQL database in North Europe. PostgreSQL has no public endpoint; the Container Apps workload profile reaches it over a dedicated VNet and private DNS zone.

## Design

| Component | Configuration |
| --- | --- |
| Container Apps | Workload Profiles environment with Consumption profile, 0-1 replicas, 0.25 vCPU / 0.5 GiB, zone redundancy disabled |
| PostgreSQL Flexible Server | B1ms, PostgreSQL 17, 32 GiB Premium SSD, 7-day backup retention, no HA or geo-redundant backup |
| Networking | Dedicated ACA `/27` subnet and PostgreSQL `/28` delegated subnet in `10.40.0.0/24`; private DNS; public ingress enabled only after image deployment |
| Registry | Shared ACR Basic from `foundation`; public authenticated registry endpoint, admin account disabled, Container App pulls using a user-assigned identity |
| Logs | Stream-only Container Apps logs; no Log Analytics workspace |

The database's 32 GiB provisioned storage is the service minimum and cannot be reduced in place. Storage auto-grow is disabled to avoid unbounded cost increases; monitor capacity and plan an explicit increase before it fills. PostgreSQL's application connection uses the server administrator account because the current app does not provision/use a separate Entra identity or database role.

Terraform stores the generated database password, app `SECRET_KEY`, and admin password hash in the remote state and Container Apps secrets. Keep local `terraform.tfvars` private and retain the bootstrap storage account's Entra ID/RBAC protections. Marking a Terraform value `sensitive` only hides it from normal CLI output; it does not remove it from state.

## Prerequisites

- Terraform `>= 1.5`, Azure CLI, Docker, and an Azure subscription logged in with `az login`.
- `foundation` applied and its state container available.
- The `app-container` state container created by `bootstrap`.
- The Collaboration source repository available at `APP_SOURCE_DIR`.
- Permissions to create resource groups, VNet/subnets, PostgreSQL, Container Apps, managed identities, role assignments, management locks and a subscription-scoped filtered budget. PostgreSQL deployment additionally needs subnet and private DNS `join/action` permissions.

## Configure

```bash
test -f .env || cp .env.example .env
test -f terraform/terraform.tfvars || cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=../bootstrap/terraform output -json backend_env | jq -r '."vsedhrcntapp001"' > .env.backend
```

Set image values in `.env`; `.env.backend` contains the backend values from the existing `app001` container. In `terraform/terraform.tfvars`, set the subscription ID, a globally unique PostgreSQL server name and application specific secret values such as the `SECRET_KEY`, Argon2id admin hash as well as a real budget notification address.

`infrastructure_resource_group_name` defaults to **`VSEDHRRGAPP001ENV001`**. Azure creates this RG; do not create an `azurerm_resource_group` for it or point it at the existing app RG. The name is explicitly configurable in `terraform.tfvars`. `database_delete_lock_enabled = true` creates a `CanNotDelete` lock on the PostgreSQL server. The lock protects Azure management deletion while present, including inherited management operations, but does not stop SQL writes/drops. A full Terraform destroy removes its managed lock before deleting the DB; disable the lock explicitly if an intentional replacement is blocked. This is a rebuildable test stack, not an undeletable data store.

Confirm `vsedhrcntfdn001` and `vsedhrcntapp001` remain in `project_containers`; preserve all other existing state containers. Apply bootstrap only if its container list needs updating. Then prepare/apply the foundation stack first. Its outputs supply the shared ACR to this stack.

## Deploy

```bash
make prepare
make apply
make image-push
make deploy
make url
```

The first Terraform apply creates the app with a Microsoft bootstrap image and internal-only ingress. After `image-push`, `make deploy` updates the image and enables external HTTPS ingress on port 8000. Terraform deliberately ignores only the image and those two ingress fields so subsequent applies do not roll back the deployment. Use a new immutable `IMAGE_TAG` for each release.

The `deploy` target is an imperative image release; it does not build or apply Terraform. The generated Azure FQDN is served over HTTPS. A custom domain and its managed certificate require separate DNS/domain binding steps; use the app URL and `custom_domain_verification_id` outputs, and do not change an existing production DNS record until the new endpoint is verified.

If the release image is already in Foundation ACR, skip `make image-push` and run `make deploy IMAGE_TAG=<existing-version>` after applying the environment. Preserve the intended image tag; changing the environment does not delete the Foundation registry.

### Expected plan when naming the infrastructure RG

Setting the infrastructure RG name on the previously deployed default environment is a replacement in AzureRM 4.81. Expected changes (prediction, not an executed Terraform plan):

- Replace the Container Apps environment and its dependent Container App. Expect downtime, a changed Azure-generated app hostname/IP, and a need to rebind custom DNS/domain/certificates. The former managed infrastructure is removed through the environment lifecycle.
- Create the new Azure-managed RG under `VSEDHRRGAPP001ENV001`, the DB lock and a subscription-scoped filtered budget. The old RG-scoped budget is removed because it cannot include the managed RG.
- Keep PostgreSQL, its logical database and password, the VNet, DB subnet, DNS and ACR pull identity at their current Terraform addresses. A naming-only environment replacement should not replace these resources; inspect the actual plan for drift before applying.

To inspect this yourself, run `make plan` and `make show`; these commands are not part of local validation. Only apply the freshly reviewed plan. Afterwards run `make deploy IMAGE_TAG=<existing-version>` and rebind the custom domain if used. During the first apply the replacement app intentionally uses the bootstrap image until that deploy. No saved plan, live state or Azure resource was changed while implementing this code.

### Custom Domain & HTTPS

Deploy the app first with `make deploy`. For a subdomain such as `app.example.com`, the DNS provider must point its `CNAME` directly to the generated Container App FQDN; do not put a proxy or intermediate CNAME in front of it. Add a `TXT` record named `asuid.app` with the verification value. If a CAA policy exists at the root domain, it must allow `0 issue digicert.com`.

From `app-container/`, run `make set-custom-url` (alias: `make register-hostname`). Enter the full lowercase hostname when prompted. The target prints the expected CNAME/TXT values and checks DNS. On the first run, DNS is probably not configured yet, so it exits without binding. Create the records, wait for propagation, then run the same target again. It raises the minimum replica count to one and binds the hostname with an Azure-managed certificate.

To retry a failed issuance or renewal, run `make renew-certificate` and enter the hostname again. It rechecks DNS, ensures one replica is running, and resubmits the managed-certificate binding. Confirm the domain shows **Secured** in Azure and verify `https://<your-domain>/api/v1/health` before changing any existing production DNS record.

`make scale-one` keeps one replica running; `make scale-zero` returns the app to scale-to-zero. Both are runtime overrides, and Terraform ignores changes to `min_replicas` so a later `apply` does not undo them. Microsoft requires the app to be running for certificate validation and renewal, so automatic renewal is not guaranteed while scaled to zero. Keeping one replica running costs extra compute; if you scale to zero, use `make renew-certificate` when renewal is needed. See [Microsoft's managed-certificate requirements](https://learn.microsoft.com/en-us/azure/container-apps/custom-domains-managed-certificates).

`make logs` streams the current Container Apps logs. Logs are not retained in a Log Analytics workspace by this cost-minimal configuration.

## Cost and operations

Scale-to-zero removes replica compute cost when idle, but PostgreSQL compute/storage, ACR, and the custom-VNet Container Apps networking resources continue to incur charges. One **subscription-scoped budget filtered by `ResourceGroupName`** combines the app RG (already including PostgreSQL), the configured managed RG and the former `ME_…` RG to retain this month's old-network charges after replacement. `budget_additional_resource_group_names` can add further historical RGs. `budget_amount` is the shared total, not a separate allowance per RG. The shared Foundation ACR remains outside this app budget. Budgets send notifications only; they do not cap or stop spending. The old VM and its registry remain independent and continue billing until separately decommissioned.

### Database backup

```bash
make db-backup
# Optional explicit local destination and name (without file extension):
make db-backup DB_BACKUP_DIR=/private/backup/location DB_BACKUP_NAME=before-env-rebuild
```

This creates a **logical custom-format `pg_dump` export**, not a new Terraform plan or an Azure-managed recovery point. The shared helper reads the existing state with `terraform state pull` into memory only, resolves the DB connection/password, then uses Azure CLI for current server metadata and local `pg_dump` with TLS. It works before the first apply of these changes; no new outputs have to be persisted. Prerequisites: an already initialized backend with this stack's existing DB state, Azure CLI login, Python 3, PostgreSQL client `pg_dump` at least as new as the server, and **private network access to the DB** (for example VPN or a private runner). A normal internet-connected laptop cannot reach this private server; the command does not create a VPN or temporarily expose PostgreSQL. The backup target never runs init/apply/refresh/plan itself, never prints raw state and does not save it to disk.

The password is passed through `PGPASSWORD` only, without printing it or placing it in command arguments. `backups/` is gitignored; exports are mode 600 and existing files are not overwritten. Keep dumps in a protected location outside resources you intend to delete. Verify a restore into an isolated PostgreSQL target before relying on the backup; listing an archive is not a restore test.

An optional `make db-backup DB_BACKUP_MODE=azure-managed` invokes an Azure on-demand server backup. **B1ms/Burstable does not support this feature**, so the command rejects the current tier before making a backup request. It never upgrades the server. On supported tiers, these are service recovery points (maximum seven on-demand backups, server retention policy), not downloadable exports or backups that survive arbitrary server deletion. Regular automatic backups/PITR remain configured independently. See [Microsoft: on-demand backup limitations](https://learn.microsoft.com/en-us/azure/postgresql/backup-restore/concepts-backup-restore#on-demand-backups).

### Relationship to `app-service`

The sibling [`app-service`](../app-service/README.md) is a separate alternative implementation using Foundation ACR. Its default resource names, address space and backend key are intentionally independent for testing. Do not point both active stacks at the same resources through different states. A later switch using the **same backend blob/workspace and the same resource addresses** can retain resources already in that state; those resources do not need importing again. Names, immutable attributes, passwords and DB/DNS references must also match. An import is relevant only for resources not yet managed in the selected state. Decide between state reuse and a clean test rebuild separately; neither was executed here.

Before enabling public ingress, verify the app's `X-Forwarded-For` trust boundary with the Container Apps edge; the current server trusts forwarded headers and keys its in-memory rate limiter by client IP. The app also runs Alembic migrations at container startup. Single revision mode and a one-replica maximum reduce but do not eliminate overlap during revisions or platform restarts. Confirm migration behavior and rate-limit requirements before treating this as a high-availability or multi-replica design.
