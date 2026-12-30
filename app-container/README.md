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
- Permissions to create resource groups, VNet/subnets, PostgreSQL, Container Apps, managed identities, role assignments, and budgets. PostgreSQL deployment additionally needs subnet and private DNS `join/action` permissions.

## Configure

```bash
test -f .env || cp .env.example .env
test -f terraform/terraform.tfvars || cp terraform/terraform.tfvars.example terraform/terraform.tfvars
terraform -chdir=../bootstrap/terraform output -json backend_env | jq -r '."vsedhrcntapp001"' > .env.backend
```

Set image values in `.env`; `.env.backend` contains the backend values from the existing `app001` container. In `terraform/terraform.tfvars`, set the subscription ID, a globally unique PostgreSQL server name and application specific secret values such as the `SECRET_KEY`, Argon2id admin hash as well as a real budget notification address.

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

### Custom Domain & HTTPS

For a subdomain such as `app.example.com`, point its `CNAME` directly to the generated Container App FQDN (no proxy or intermediate CNAME). Add a `TXT` record named `asuid.app` whose value is the app's custom-domain verification ID. If a CAA policy exists at the root domain, it must allow `0 issue digicert.com`.

After both records have propagated, run these commands from `app-container/`:

```bash
DOMAIN="app.example.com"
RESOURCE_GROUP="$(terraform -chdir=terraform output -raw resource_group_name)"
CONTAINER_APP="$(terraform -chdir=terraform output -raw container_app_name)"
ENVIRONMENT_ID="$(az containerapp show \
  --name "$CONTAINER_APP" \
  --resource-group "$RESOURCE_GROUP" \
  --query properties.managedEnvironmentId \
  --output tsv)"
APP_FQDN="$(terraform -chdir=terraform output -raw container_app_url | sed 's#^https://##')"
VERIFICATION_ID="$(terraform -chdir=terraform output -raw custom_domain_verification_id)"

printf 'CNAME target: %s\nTXT value: %s\n' "$APP_FQDN" "$VERIFICATION_ID"
dig +short CNAME "$DOMAIN"
dig +short TXT "asuid.$DOMAIN"
```

Confirm the DNS answers match the displayed values, then keep the app running during certificate issuance. This stack defaults to scale-to-zero, so temporarily set one replica before validation:

```bash
az containerapp update \
  --name "$CONTAINER_APP" \
  --resource-group "$RESOURCE_GROUP" \
  --min-replicas 1 \
  --max-replicas 1
curl -fsS "https://$APP_FQDN/api/v1/health"
```

Register and bind the hostname. Without a supplied certificate, `hostname bind` looks for or creates a free managed certificate:

```bash
az containerapp hostname add \
  --hostname "$DOMAIN" \
  --name "$CONTAINER_APP" \
  --resource-group "$RESOURCE_GROUP"

az containerapp hostname bind \
  --hostname "$DOMAIN" \
  --name "$CONTAINER_APP" \
  --resource-group "$RESOURCE_GROUP" \
  --environment "$ENVIRONMENT_ID" \
  --validation-method CNAME

az containerapp hostname list \
  --name "$CONTAINER_APP" \
  --resource-group "$RESOURCE_GROUP" \
  --output table
```

Wait until the Azure portal reports the custom domain as **Secured**, then verify `curl -fsS "https://$DOMAIN/api/v1/health"`. Keep the app running for automatic certificate renewal. Because the default `container_app_min_replicas` is `0`, scale-to-zero does not guarantee that renewal validation can reach a running app. For reliable automatic renewal, set `container_app_min_replicas = 1` in `terraform/terraform.tfvars`, then run `make prepare` and `make apply`; this incurs ongoing replica cost. Returning to zero saves compute but means you must ensure the app is running when Azure renews the certificate. Do not change a live production DNS record until the new hostname and health check are verified.

See [Microsoft's managed-certificate requirements](https://learn.microsoft.com/en-us/azure/container-apps/custom-domains-managed-certificates) and [Azure CLI hostname commands](https://learn.microsoft.com/en-us/cli/azure/containerapp/hostname).

`make logs` streams the current Container Apps logs. Logs are not retained in a Log Analytics workspace by this cost-minimal configuration.

## Cost and operations

Scale-to-zero removes replica compute cost when idle, but PostgreSQL compute/storage, ACR, and the custom-VNet Container Apps networking resources continue to incur charges. Resource Group budgets send notifications only; they do not cap or stop spending. The old VM and its registry remain independent and continue billing until separately decommissioned.

Before enabling public ingress, verify the app's `X-Forwarded-For` trust boundary with the Container Apps edge; the current server trusts forwarded headers and keys its in-memory rate limiter by client IP. The app also runs Alembic migrations at container startup. Single revision mode and a one-replica maximum reduce but do not eliminate overlap during revisions or platform restarts. Confirm migration behavior and rate-limit requirements before treating this as a high-availability or multi-replica design.
