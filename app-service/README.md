# Consulting Time Tracker Collaboration on Azure App Service

This stack deploys the same Collaboration API/web image as `app-container`, using Linux App Service Basic B1 and a private PostgreSQL Flexible Server in North Europe. The image is pulled from the existing shared Foundation ACR; a new registry or image build is not required.

The default configuration is an **independent test stack** with its own Resource Group, network, database and state. Reusing the existing ACA database/state is a separate, explicit choice; do not point both configurations at the same resources concurrently. No plan, apply or migration is implicit in this folder.

## Design

| Component | Configuration |
| --- | --- |
| App Service | Linux B1 plan, one worker, Always On, one custom container, public HTTPS, minimum TLS 1.2, FTP and publishing basic auth disabled |
| PostgreSQL Flexible Server | B1ms, PostgreSQL 17, 32 GiB Premium SSD, 7-day backup retention, no HA or geo-redundant backup |
| Networking | Dedicated `Microsoft.Web/serverFarms` `/26` integration subnet and PostgreSQL `/28` delegated subnet in `10.41.0.0/24`; private DNS; no public PostgreSQL access |
| Registry | Existing shared ACR Basic from `foundation`; authenticated public registry endpoint; pull through a user-assigned Managed Identity with `AcrPull` |
| Database protection | Configurable `CanNotDelete` resource lock on the PostgreSQL server, enabled by default |
| Budget | Resource Group budget includes the App Service plan, PostgreSQL and resources in this stack; Foundation ACR/state are separate |
| Health and logs | `/api/v1/health` probes the DB; HTTP filesystem logs retain at most 25 MB/3 days; no Log Analytics workspace |

Request flow: client → App Service's managed public HTTPS frontend → container on port 8000. Database flow: container → regional VNet Integration subnet → PostgreSQL private address on TCP 5432. The existing Private DNS link resolves the database name within the VNet. Integration is outbound connectivity; it does not make the app frontend private. ACR image pulls and ordinary internet egress use App Service's standard platform path, without routing all traffic into the VNet or adding a NAT Gateway.

Unlike VNet-integrated ACA, this design does not create an ACA Environment, its infrastructure Resource Group, or separately billed ACA Load Balancer/Public IP resources. Regional VNet Integration has no additional feature charge beyond the App Service plan. B1 is always billed, including while the web app is stopped; it has no ACA-style scale-to-zero and no deployment slots. One worker and a database without HA are not an end-to-end high-availability design. [VNet Integration](https://learn.microsoft.com/en-us/azure/app-service/overview-vnet-integration), [App Service Linux pricing](https://azure.microsoft.com/en-us/pricing/details/app-service/linux/), [Deployment slots](https://learn.microsoft.com/en-us/azure/app-service/deploy-staging-slots).

The database's 32 GiB provisioned storage is the service minimum and cannot be reduced in place. Storage auto-grow is disabled; monitor capacity before it fills. The application still connects as database administrator because its normal container startup performs Alembic schema migrations. Introducing a separate database role needs the corresponding migration privileges and is not part of this infrastructure alternative.

Terraform stores the generated DB password, application `SECRET_KEY` and admin password hash in remote state and Web App settings. `sensitive` hides normal output; it does not remove secrets from state. Keep local `terraform.tfvars` private and protect the bootstrap storage account with Entra ID/RBAC. The backup helper reads the required state attributes in memory without adding a password output.

## Prerequisites

- Terraform `>= 1.5`, Azure CLI and an Azure subscription logged in with `az login`.
- `foundation` applied, its state accessible and the versioned Collaboration image already pushed to that ACR. Use a Linux AMD64-compatible image; no registry admin credentials are needed.
- A separate `app-service` state container created through `bootstrap`, or an explicitly reviewed same-state transition as described below.
- Permission to create Resource Groups, VNet/subnets, PostgreSQL, App Service plans/apps, identities, role assignments, management locks and budgets. PostgreSQL also needs subnet/private-DNS join permissions. Subscription availability, globally unique names and B1/B1ms region capacity are checked during an actual deployment, not by local validation.
- For optional local image builds only: Docker and the Collaboration source at `APP_SOURCE_DIR`.
- For `make db-backup` in default dump mode: `pg_dump` and `pg_restore` version 17 or newer, plus private routing and DNS from the executing machine to the database. Azure CLI authentication alone does not provide private network connectivity.

## Configure

```bash
test -f .env || cp .env.example .env
test -f terraform/terraform.tfvars || cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

For an independent test, add **`vsedhrcntapps001`** to the existing `bootstrap` `project_containers` list, preserving every existing entry, and apply that bootstrap change yourself. Do not copy the old ACA backend configuration unchanged. Export the matching values after that container exists:

```bash
terraform -chdir=../bootstrap/terraform output -json backend_env | jq -r '."vsedhrcntapps001"' > .env.backend
```

The defaults use `STATE_CONTAINER_NAME=vsedhrcntapps001`, `STATE_KEY=app-service.tfstate`, Resource Group `VSEDHRRGAPPSERVICE001`, Web App `vsedhrwebctt001` and database server `vsedhrpsqlapps001`. Change globally unique app/database names if unavailable. The network `10.41.0.0/24` deliberately differs from the ACA example; adjust it if it overlaps your actual networks.

In private `terraform/terraform.tfvars`, set the subscription, real budget recipient, app secrets, `container_image_repository` and **an existing versioned `container_image_tag`** from Foundation ACR. The placeholder and `latest` are rejected. Use `.env` `IMAGE_NAME`/`IMAGE_TAG` for later `make deploy` releases and keep them consistent with the first-provisioning values initially. A tag must remain immutable in your release process; the configuration cannot prevent somebody overwriting it in ACR.

The shared Foundation ACR is read through its existing separate state, with `vsedhrcntfdn001` / `foundation.tfstate` defaults. Registry name, login server and ID are not duplicated locally. Azure must allow ARM-audience tokens for Managed Identity image pulls; leave the registry's admin account disabled. New role assignments can take time to propagate, so a first pull can transiently fail. [Managed Identity ACR pulls](https://learn.microsoft.com/en-us/azure/app-service/configure-custom-container?pivots=container-linux#use-managed-identity-to-pull-an-image-from-azure-container-registry).

## Deploy

The commands below are for the operator; creating this code does not execute them:

```bash
make prepare
make show
make apply
make url
```

`prepare` formats, initializes, validates and writes a Terraform plan. Review the saved plan before `apply`. The initial apply starts the real existing ACR image directly, with `WEBSITES_PORT=8000`, Always On and the private DB connection. There is no Microsoft quickstart/bootstrap image. The application's existing `alembic upgrade head` startup handles an empty test database automatically; no manual database migration is required for a fresh environment.

A later image-only release uses the existing image without rebuilding it:

```bash
make deploy IMAGE_TAG=your-existing-version
```

Terraform ignores only `site_config[0].application_stack[0].docker_image_name`, so future applies preserve imperative image releases. All other app settings and identity/network configuration stay Terraform-owned. `make deploy` verifies the ACR tag exists and updates the Web App's container image. Check `https://<app-host>/api/v1/health` afterwards; a successful CLI update is not an application health check. In B1, image updates/restarts can interrupt requests.

`make image-push` remains available with the same Docker build convention as `app-container`, but is optional when Foundation already has the desired image. It builds/pushes a tag; it does not deploy it.

`make logs` streams App Service logs. `make start`, `make stop` and `make restart` control the web app. Stopping does **not** stop App Service plan billing; there is deliberately no misleading `scale-zero` target.

### Custom Domain & HTTPS

The default `azurewebsites.net` endpoint already has platform HTTPS. For a custom subdomain, set a direct `CNAME` to the default hostname and the `asuid.<subdomain>` TXT ownership record. `make set-custom-url` (alias `make register-hostname`) prompts for the hostname, prints the expected values, checks DNS, and then asks before adding the hostname and creating/binding a free App Service Managed Certificate. Configure DNS and retry if the first check fails. The helper handles subdomains, not apex-domain A records or wildcard certificates.

The certificate requires the public hostname/DNS prerequisites, including any applicable CAA/DigiCert permission. Do not promise zero-downtime replacement of an existing production binding: DNS and certificate issuance can require a maintenance window. Test the new default endpoint first. [Managed certificate requirements](https://learn.microsoft.com/en-us/azure/app-service/configure-ssl-certificate#create-a-free-managed-certificate).

App Service renews its Managed Certificates automatically while prerequisites remain valid. `make renew-certificate` is a compatibility helper: it checks DNS and rebinds the existing certificate, creating one only when none is present. It does not force an early renewal of an existing Azure-managed certificate. Confirm HTTPS and `/api/v1/health` manually after any binding change.

### Database backup

```bash
make db-backup
make db-backup DB_BACKUP_NAME=before-rebuild DB_BACKUP_DIR=/absolute/private/backup-folder
```

The default `DB_BACKUP_MODE=dump` invokes the shared `../scripts/db-backup-from-state.py` / `db-backup.sh`. It reads `terraform state pull` into memory only, uses Azure CLI for current server metadata and runs a logical `pg_dump` over the private database connection. The backend must already be initialized with an existing DB state; the command never runs init, refresh, plan or apply. No new outputs need an apply before backup. The password passes through an environment variable, not a command-line argument; raw state is neither printed nor saved. Dumps are local backup files, distinct from Azure's service-managed recovery points. Keep them outside version control and outside resources you intend to delete; `backups/` is gitignored. A successful dump/archive check does not replace a restore test.

This default B1ms server is **Burstable**, which does not support Azure on-demand service-managed backups. `DB_BACKUP_MODE=azure-managed` is only for a separately configured supported PostgreSQL tier; the helper must reject Burstable rather than silently upgrading it. Automated service backups and the configured PITR window remain available, but are not a portable dump for an intentional full teardown. If your laptop cannot route/resolve the private endpoint, run the dump from an authorized VNet-connected environment; the Make target does not create a VPN or temporary public database access.

## Cost and operations

The budget includes PostgreSQL compute/storage along with the App Service plan because both live in this stack's Resource Group. Shared ACR/state resources have their own scope and continue billing independently. Budgets send notifications; they do not cap spending. An independent test stack duplicates DB/compute costs while both stacks exist. Removing the old ACA environment and its managed infrastructure is a separate operator action after the target is accepted.

The existing app trusts forwarded headers and uses the first `X-Forwarded-For` value for rate limiting. Verify App Service's effective proxy/header trust boundary before public production use. A one-worker limit does not rule out transient process overlap during platform maintenance or replacement. Do not mix a hosting switch, a new application release and database schema changes without checking startup-migration compatibility.

### Existing resources and Terraform state

Three cases are different:

1. **Independent rebuild/test:** keep this folder's separate backend, names and database. Nothing is imported from ACA. Foundation ACR is shared, so the existing image remains available.
2. **Replace ACA using the exact same backend/state:** Terraform already knows the retained resources. If their full Terraform addresses **and properties** match, they do **not** need another import. This stack deliberately keeps addresses such as `azurerm_resource_group.this`, `azurerm_virtual_network.this`, `azurerm_subnet.database`, `azurerm_postgresql_flexible_server.this`, `azurerm_postgresql_flexible_server_database.this`, DNS resources, `random_password.database`, identity and ACR role assignment. Set the variables to the real old names/CIDRs/credentials first; the independent defaults would otherwise request replacements. The ACA resources absent from this configuration would be scheduled for deletion and App Service resources for creation. A reviewed plan is still essential.
3. **Move resource ownership to another state:** use a separately reviewed state migration/import procedure, retaining exact IDs and secrets. Never leave the same live resource managed by both states. Importing the server alone does not import the random password, DNS, roles or other dependency state.

For same-state reuse of the documented ACA defaults, the override set includes Resource Group `VSEDHRRGAPP001`, VNet `VSEDHRVNETAPP001`, DB subnet `VSEDHRSNETAPPDB001` / `10.40.0.32/28`, VNet space `10.40.0.0/24`, original PostgreSQL name/version/database, Private DNS zone `vsedhrctt.private.postgres.database.azure.com`, link `VSEDHRPDNSLNKAPP001` and identity `VSEDHRIDAPPACR001`. An unused App Service integration range such as `10.40.0.64/26` must be confirmed before use. Preserve existing app secret and generated-password state; do not create a second owner. Budget and lock properties must also be compared; matching addresses alone do not guarantee a no-op.

Do not run commands alternately from the ACA and App Service configurations against the same backend after choosing one as the active desired state. The migration/rebuild choice remains with the operator; this change prepares the alternative but does not choose, initialize or execute it.
