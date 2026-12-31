# Lokaler Terraform-, Login- und Image-Deploy-Workflow fuer Azure App Service
# Terraform-State liegt remote im ueber bootstrap bereitgestellten Blob Container.

### Konfiguration ###
# .env enthaelt Image-/Buildwerte; .env.backend enthaelt Werte aus bootstrap.
-include .env
-include .env.backend

WORKSPACE_NAME ?= app-service
WORKING_DIR    ?= terraform
TFVARS_FILE    ?= terraform.tfvars
PLAN_FILE      ?= $(WORKSPACE_NAME).tfplan

# Azure Remote State (erstellt ueber ../bootstrap)
STATE_RG_NAME         ?= MYORGRGTFS001
STATE_STORAGE_ACCOUNT ?=
STATE_CONTAINER_NAME  ?= myorgcntapps001
STATE_KEY             ?= $(WORKSPACE_NAME).tfstate
USE_AZUREAD_AUTH      ?= true

# Foundation Remote State, aus dem die ACR-Referenz gelesen wird
FOUNDATION_STATE_CONTAINER_NAME ?= myorgcntfdn001
FOUNDATION_STATE_KEY             ?= foundation.tfstate

# Container Image und Build-Kontext
IMAGE_NAME     ?= app
IMAGE_TAG      ?= replace-with-version-tag
APP_SOURCE_DIR ?= ../../app-repo
APP_PLATFORM   ?= linux/amd64

BACKEND_CONFIG := -backend-config="resource_group_name=$(STATE_RG_NAME)" \
                  -backend-config="storage_account_name=$(STATE_STORAGE_ACCOUNT)" \
                  -backend-config="container_name=$(STATE_CONTAINER_NAME)" \
                  -backend-config="key=$(STATE_KEY)" \
                  -backend-config="use_azuread_auth=$(USE_AZUREAD_AUTH)"

TF := terraform -chdir=$(WORKING_DIR)
STATE_ARGS := -var="state_storage_account_name=$(STATE_STORAGE_ACCOUNT)" \
              -var="state_resource_group_name=$(STATE_RG_NAME)" \
              -var="foundation_state_container_name=$(FOUNDATION_STATE_CONTAINER_NAME)" \
              -var="foundation_state_key=$(FOUNDATION_STATE_KEY)"

ADD_CUSTOM_HOSTNAME ?= false
DNS_SERVER          ?= 8.8.8.8

.PHONY: help check-login check-tfvars check-backend check-app-source check-image-tag azure-login fmt init init-reconfigure validate plan prepare apply destroy show output state list refresh clean url image-push deploy logs start stop restart db-backup set-custom-url register-hostname renew-certificate bind-managed-certificate

help:
	@echo "=================================================="
	@echo "app-service - Azure App Service + private PostgreSQL"
	@echo "Workspace: $(WORKSPACE_NAME) ($(WORKING_DIR))"
	@echo "=================================================="
	@echo ""
	@echo "Azure & Terraform:"
	@echo "  make azure-login      - Azure CLI Login durchfuehren"
	@echo "  make fmt              - Terraform-Code formatieren"
	@echo "  make init             - Terraform mit Azure Remote Backend initialisieren"
	@echo "  make init-reconfigure - Terraform Backend neu konfigurieren (-reconfigure)"
	@echo "  make validate         - Terraform-Konfiguration validieren"
	@echo "  make plan             - Terraform-Plan erstellen ($(PLAN_FILE))"
	@echo "  make prepare          - Format -> Init -> Validate -> Plan"
	@echo "  make apply            - Gespeicherten Terraform-Plan ausfuehren"
	@echo "  make destroy          - App, Datenbank und VNet zerstoeren (VORSICHT!)"
	@echo "  make show             - Aktuellen Terraform-Plan anzeigen"
	@echo "  make output           - Terraform-Outputs anzeigen"
	@echo "  make state / list     - Verwaltete Ressourcen auflisten"
	@echo "  make refresh          - Remote State mit Azure synchronisieren"
	@echo "  make db-backup        - PostgreSQL-Dump auf Azure"
	@echo "  make clean            - Lokale Plan-Dateien bereinigen (State bleibt erhalten)"
	@echo ""
	@echo "Image & App Deployment:"
	@echo "  make image-push       - Image bauen und in die Foundation-ACR pushen"
	@echo "  make deploy           - Vorhandenes ACR-Image bereitstellen"
	@echo "  make url              - App-URL anzeigen"
	@echo "  make logs             - App-Service-Containerlogs streamen"
	@echo "  make start / stop     - App starten/stoppen (Plan bleibt kostenpflichtig)"
	@echo "  make restart          - App neu starten"
	@echo "  make set-custom-url   - DNS pruefen, Hostname + Managed Certificate binden"
	@echo "  make register-hostname - Alias fuer set-custom-url"
	@echo "  make renew-certificate - Managed-Certificate-Status pruefen und TLS erneut binden"
	@echo ""
	@echo "Konfiguration:"
	@echo "  WORKSPACE_NAME                 = $(WORKSPACE_NAME)"
	@echo "  WORKING_DIR                    = $(WORKING_DIR)"
	@echo "  TFVARS_FILE                    = $(TFVARS_FILE)"
	@echo "  PLAN_FILE                      = $(PLAN_FILE)"
	@echo "  STATE_RG_NAME                  = $(STATE_RG_NAME)"
	@echo "  STATE_STORAGE_ACCOUNT          = $(STATE_STORAGE_ACCOUNT)"
	@echo "  STATE_CONTAINER_NAME           = $(STATE_CONTAINER_NAME)"
	@echo "  STATE_KEY                      = $(STATE_KEY)"
	@echo "  USE_AZUREAD_AUTH               = $(USE_AZUREAD_AUTH)"
	@echo "  FOUNDATION_STATE_CONTAINER_NAME = $(FOUNDATION_STATE_CONTAINER_NAME)"
	@echo "  FOUNDATION_STATE_KEY            = $(FOUNDATION_STATE_KEY)"
	@echo "  IMAGE_NAME                     = $(IMAGE_NAME)"
	@echo "  IMAGE_TAG                      = $(IMAGE_TAG)"
	@echo "  APP_SOURCE_DIR                 = $(APP_SOURCE_DIR)"
	@echo "  APP_PLATFORM                   = $(APP_PLATFORM)"
	@echo ""

check-login:
	@az account show --output none 2>/dev/null || \
		(echo "Azure CLI nicht eingeloggt. Bitte zuerst 'make azure-login' ausfuehren." && exit 1)

check-tfvars:
	@if [ ! -f "$(WORKING_DIR)/$(TFVARS_FILE)" ]; then \
		echo "Datei $(WORKING_DIR)/$(TFVARS_FILE) nicht gefunden."; \
		echo "Bitte kopieren: cp $(WORKING_DIR)/terraform.tfvars.example $(WORKING_DIR)/$(TFVARS_FILE)"; \
		exit 1; \
	fi

check-backend:
	@if [ -z "$(STATE_STORAGE_ACCOUNT)" ]; then \
		echo "STATE_STORAGE_ACCOUNT ist nicht gesetzt."; \
		echo "Backendwerte aus bootstrap nach .env.backend exportieren."; \
		echo "Oder direkt uebergeben: make init STATE_STORAGE_ACCOUNT=<storage-account>"; \
		exit 1; \
	fi
	@if [ -z "$(STATE_CONTAINER_NAME)" ]; then \
		echo "STATE_CONTAINER_NAME ist nicht gesetzt. bootstrap project_containers pruefen."; \
		exit 1; \
	fi

check-app-source:
	@if [ ! -f "$(APP_SOURCE_DIR)/backend/Dockerfile" ]; then \
		echo "Dockerfile nicht gefunden: $(APP_SOURCE_DIR)/backend/Dockerfile"; \
		exit 1; \
	fi

check-image-tag:
	@case "$(IMAGE_TAG)" in ""|latest|replace-with-version-tag|*[!a-zA-Z0-9_.-]*) \
		echo "IMAGE_TAG fehlt oder ist ungueltig. Bitte einen unveraenderlichen Release-Tag setzen."; \
		exit 1;; \
	esac

azure-login:
	@echo "Fuehre Azure CLI Login durch..."
	az login
	@echo "Aktuelle Subscription:"
	@az account show --output table

fmt:
	$(TF) fmt -recursive

init: check-login check-backend
	@echo "Initialisiere Terraform mit Azure Remote Backend..."
	@echo "Storage Account: $(STATE_STORAGE_ACCOUNT) | Container: $(STATE_CONTAINER_NAME) | Key: $(STATE_KEY)"
	$(TF) init $(BACKEND_CONFIG)

init-reconfigure: check-login check-backend
	@echo "Rekonfiguriere Azure Remote Backend..."
	$(TF) init -reconfigure $(BACKEND_CONFIG)

validate:
	$(TF) validate

plan: check-login check-tfvars check-backend init validate
	@echo "Erstelle Terraform-Plan ($(TFVARS_FILE))..."
	$(TF) plan -var-file="$(TFVARS_FILE)" $(STATE_ARGS) -out="$(PLAN_FILE)"

prepare: fmt plan
	@echo "Workspace $(WORKSPACE_NAME) ist bereit fuer 'make apply'."

apply: check-login
	@if [ ! -f "$(WORKING_DIR)/$(PLAN_FILE)" ]; then \
		echo "Plan-Datei $(WORKING_DIR)/$(PLAN_FILE) nicht gefunden. Bitte zuerst 'make plan' ausfuehren."; \
		exit 1; \
	fi
	@echo "=================================================="
	@echo "WARNUNG: Terraform Apply fuer $(WORKSPACE_NAME)"
	@echo "Plan: $(WORKING_DIR)/$(PLAN_FILE)"
	@echo "=================================================="
	@printf "Moechten Sie fortfahren? [y/N] " && read ans && [ "$${ans:-N}" = "y" ]
	$(TF) apply "$(PLAN_FILE)"
	@rm -f "$(WORKING_DIR)/$(PLAN_FILE)"

destroy: check-login check-tfvars check-backend init
	@echo "=================================================="
	@echo "GEFAHR: Terraform Destroy fuer $(WORKSPACE_NAME)"
	@echo "App, private Datenbank und Netzwerk werden geloescht!"
	@echo "Terraform entfernt dabei auch den verwalteten DB-Loeschschutz."
	@echo "=================================================="
	@printf "Sind Sie SICHER, dass Sie fortfahren moechten? [y/N] " && read ans && [ "$${ans:-N}" = "y" ]
	$(TF) destroy -var-file="$(TFVARS_FILE)" $(STATE_ARGS)

show:
	@if [ ! -f "$(WORKING_DIR)/$(PLAN_FILE)" ]; then \
		echo "Plan-Datei $(WORKING_DIR)/$(PLAN_FILE) nicht gefunden. Bitte zuerst 'make plan' ausfuehren."; \
		exit 1; \
	fi
	$(TF) show "$(PLAN_FILE)"

output:
	$(TF) output

state list:
	@echo "Verwaltete Ressourcen in $(WORKSPACE_NAME):"
	$(TF) state list

refresh: check-login check-tfvars check-backend
	@echo "Synchronisiere Remote State mit Azure-Infrastruktur..."
	$(TF) refresh -var-file="$(TFVARS_FILE)" $(STATE_ARGS)

clean:
	@echo "Bereinige lokale Terraform-Plan-Dateien..."
	rm -f $(WORKING_DIR)/*.tfplan

url:
	$(TF) output -raw app_service_url

image-push: check-login check-backend check-app-source check-image-tag init
	@set -eu; \
	ACR_NAME="$$($(TF) output -raw acr_name)"; \
	LOGIN_SERVER="$$($(TF) output -raw acr_login_server)"; \
	IMAGE="$$LOGIN_SERVER/$(IMAGE_NAME):$(IMAGE_TAG)"; \
	az acr login --name "$$ACR_NAME"; \
	docker build --platform "$(APP_PLATFORM)" -f "$(APP_SOURCE_DIR)/backend/Dockerfile" -t "$$IMAGE" "$(APP_SOURCE_DIR)"; \
	docker push "$$IMAGE"; \
	echo "Pushed $$IMAGE"

deploy: check-login check-backend check-image-tag init
	@set -eu; \
	SUBSCRIPTION_ID="$$($(TF) output -raw subscription_id)"; \
	ACR_NAME="$$($(TF) output -raw acr_name)"; \
	LOGIN_SERVER="$$($(TF) output -raw acr_login_server)"; \
	APP_NAME="$$($(TF) output -raw app_service_name)"; \
	RG_NAME="$$($(TF) output -raw resource_group_name)"; \
	IMAGE="$$LOGIN_SERVER/$(IMAGE_NAME):$(IMAGE_TAG)"; \
	az acr repository show --subscription "$$SUBSCRIPTION_ID" --name "$$ACR_NAME" --image "$(IMAGE_NAME):$(IMAGE_TAG)" --output none; \
	az webapp config container set --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --name "$$APP_NAME" --container-image-name "$$IMAGE" --output none; \
	echo "Updated image to $$IMAGE"; \
	echo "Verify health at $$($(TF) output -raw app_service_url)/api/v1/health"

logs: check-login check-backend init
	@set -eu; \
	SUBSCRIPTION_ID="$$($(TF) output -raw subscription_id)"; \
	RG_NAME="$$($(TF) output -raw resource_group_name)"; \
	APP_NAME="$$($(TF) output -raw app_service_name)"; \
	az webapp log tail --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --name "$$APP_NAME"

start stop restart: check-login check-backend init
	@set -eu; \
	SUBSCRIPTION_ID="$$($(TF) output -raw subscription_id)"; \
	RG_NAME="$$($(TF) output -raw resource_group_name)"; \
	APP_NAME="$$($(TF) output -raw app_service_name)"; \
	az webapp $@ --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --name "$$APP_NAME"

db-backup: check-login check-backend init
	@set -eu; \
	SUBSCRIPTION_ID="$$($(TF) output -raw subscription_id)"; \
	RESOURCE_GROUP="$$($(TF) output -raw resource_group_name)"; \
	SERVER_NAME="$$($(TF) output -raw postgresql_server_name)"; \
	DATABASE_NAME="$$($(TF) output -raw database_name)"; \
	ADMIN_LOGIN="$$($(TF) output -raw postgresql_administrator_login)"; \
	az postgres flexible-server backup create \
		--subscription "$$SUBSCRIPTION_ID" \
		--resource-group "$$RESOURCE_GROUP" \
		--server-name "$$SERVER_NAME" \
		--database-name "$$DATABASE_NAME" \
		--admin-user "$$ADMIN_LOGIN" \
		--name "$$DATABASE_NAME-backup-$$({date +%Y%m%d%H%M%S})"; \
	echo "Created backup for $$DATABASE_NAME"

set-custom-url register-hostname: ADD_CUSTOM_HOSTNAME = true
renew-certificate: ADD_CUSTOM_HOSTNAME = false

set-custom-url register-hostname renew-certificate: bind-managed-certificate

bind-managed-certificate: check-login check-backend init
	@set -eu; \
	SUBSCRIPTION_ID="$$($(TF) output -raw subscription_id)"; \
	RG_NAME="$$($(TF) output -raw resource_group_name)"; \
	APP_NAME="$$($(TF) output -raw app_service_name)"; \
	APP_URL="$$($(TF) output -raw app_service_url)"; \
	APP_FQDN="$${APP_URL#https://}"; \
	VERIFICATION_ID="$$($(TF) output -raw custom_domain_verification_id)"; \
	printf "Custom hostname (for example app.example.com): "; \
	IFS= read -r DOMAIN; \
	case "$$DOMAIN" in *.*) ;; *) echo "Enter a fully qualified subdomain."; exit 1;; esac; \
	case "$$DOMAIN" in *[!a-z0-9.-]*) echo "Use lowercase DNS characters only."; exit 1;; esac; \
	DIG_SERVER_ARG="$(if $(strip $(DNS_SERVER)),@$(strip $(DNS_SERVER)),)"; \
	CNAME_TARGET="$$(dig $$DIG_SERVER_ARG +short CNAME "$$DOMAIN" | sed 's/\.$$//')"; \
	TXT_TARGET="$$(dig $$DIG_SERVER_ARG +short TXT "asuid.$$DOMAIN" | tr -d '\"' | tr -d '[:space:]')"; \
	printf "Expected CNAME: %s -> %s\n" "$$DOMAIN" "$$APP_FQDN"; \
	printf "Expected TXT: asuid.%s -> %s\n" "$$DOMAIN" "$$VERIFICATION_ID"; \
	if [ "$$CNAME_TARGET" != "$$APP_FQDN" ]; then echo "CNAME is not propagated or does not match; DNS returned '$$CNAME_TARGET'."; exit 1; fi; \
	if [ "$$TXT_TARGET" != "$$VERIFICATION_ID" ]; then echo "TXT is not propagated or does not match; DNS returned '$$TXT_TARGET'."; exit 1; fi; \
	printf "DNS checks passed. Bind hostname and managed certificate? [y/N] "; \
	IFS= read -r CONFIRM; \
	[ "$$CONFIRM" = "y" ] || { echo "Cancelled."; exit 1; }; \
	if [ "$(ADD_CUSTOM_HOSTNAME)" = "true" ]; then \
		az webapp config hostname add --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --webapp-name "$$APP_NAME" --hostname "$$DOMAIN" --output none; \
	fi; \
	THUMBPRINT="$$(az webapp config ssl list --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --query "[?canonicalName=='$$DOMAIN'].thumbprint | [0]" --output tsv)"; \
	if [ -z "$$THUMBPRINT" ]; then \
		THUMBPRINT="$$(az webapp config ssl create --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --name "$$APP_NAME" --hostname "$$DOMAIN" --query thumbprint --output tsv || true)"; \
		if [ -z "$$THUMBPRINT" ]; then \
			THUMBPRINT="$$(az webapp config ssl list --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --query "[?canonicalName=='$$DOMAIN'].thumbprint | [0]" --output tsv)"; \
		fi; \
	fi; \
	[ -n "$$THUMBPRINT" ] || { echo "No certificate thumbprint returned; retry after checking certificate status."; exit 1; }; \
	az webapp config ssl bind --subscription "$$SUBSCRIPTION_ID" --resource-group "$$RG_NAME" --name "$$APP_NAME" --hostname "$$DOMAIN" --certificate-thumbprint "$$THUMBPRINT" --ssl-type SNI --output none; \
	echo "Verify https://$$DOMAIN/api/v1/health. Azure handles managed-certificate renewal automatically."
