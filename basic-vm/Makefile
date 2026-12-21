# Lokaler Terraform-, Login- und Deploy-Workflow für basic-vm
# Angelehnt an das persönliche Azure-Terraform-Makefile-Template.

### Konfiguration ###
# Optional: lokale Backend-Variablen laden (z. B. aus bootstrap output)
-include .env.backend

WORKSPACE_NAME ?= basic-vm
WORKING_DIR    ?= terraform
TFVARS_FILE    ?= terraform.tfvars
PLAN_FILE      ?= $(WORKSPACE_NAME).tfplan
APP_DIR        ?= /opt/apps/ctt-collaboration

# Azure Remote State (erstellt über ../bootstrap)
STATE_RG_NAME         ?= VSEDHRRGTFS001
STATE_STORAGE_ACCOUNT ?=
STATE_CONTAINER_NAME  ?= vsedhrcntbasicvm001
STATE_KEY             ?= $(WORKSPACE_NAME).tfstate
USE_AZUREAD_AUTH      ?= true

BACKEND_CONFIG := -backend-config="resource_group_name=$(STATE_RG_NAME)" \
                  -backend-config="storage_account_name=$(STATE_STORAGE_ACCOUNT)" \
                  -backend-config="container_name=$(STATE_CONTAINER_NAME)" \
                  -backend-config="key=$(STATE_KEY)" \
                  -backend-config="use_azuread_auth=$(USE_AZUREAD_AUTH)"

TF := terraform -chdir=$(WORKING_DIR)

.PHONY: help check-login check-tfvars check-backend azure-login fmt init init-reconfigure validate plan prepare apply destroy show output state list refresh clean ssh cloud-init-wait deploy logs

# Standard-Target
help:
	@echo "=================================================="
	@echo "basic-vm - Terraform & Deploy Workflow"
	@echo "Workspace: $(WORKSPACE_NAME) ($(WORKING_DIR))"
	@echo "=================================================="
	@echo ""
	@echo "Azure & Terraform:"
	@echo "  make azure-login      - Azure CLI Login durchführen"
	@echo "  make fmt              - Terraform-Code formatieren"
	@echo "  make init             - Terraform mit Azure Remote Backend initialisieren"
	@echo "  make init-reconfigure - Terraform Backend neu konfigurieren (-reconfigure)"
	@echo "  make validate         - Terraform-Konfiguration validieren"
	@echo "  make plan             - Terraform-Plan erstellen ($(PLAN_FILE))"
	@echo "  make prepare          - Vollständiger Workflow: Format -> Init -> Validate -> Plan"
	@echo "  make apply            - Gespeicherten Terraform-Plan ausführen"
	@echo "  make destroy          - Infrastruktur zerstören (VORSICHT!)"
	@echo "  make show             - Aktuellen Terraform-Plan anzeigen"
	@echo "  make output           - Terraform-Outputs anzeigen"
	@echo "  make state / list     - Alle verwalteten Ressourcen auflisten"
	@echo "  make refresh          - State mit Azure synchronisieren"
	@echo "  make clean            - Lokale Plan-Dateien bereinigen (State bleibt erhalten)"
	@echo ""
	@echo "VM & App Deployment (Image wird extern in ACR gepusht):"
	@echo "  make cloud-init-wait  - Warten bis cloud-init auf der VM abgeschlossen ist"
	@echo "  make deploy           - ACR-Login, docker compose pull & up -d auf der VM ausführen"
	@echo "  make ssh              - SSH-Session zur VM öffnen"
	@echo "  make logs             - Container-Logs (docker compose logs) auf der VM anzeigen"
	@echo ""
	@echo "Konfiguration:"
	@echo "  WORKING_DIR           = $(WORKING_DIR)"
	@echo "  TFVARS_FILE           = $(TFVARS_FILE)"
	@echo "  PLAN_FILE             = $(PLAN_FILE)"
	@echo "  STATE_RG_NAME         = $(STATE_RG_NAME)"
	@echo "  STATE_STORAGE_ACCOUNT = $(STATE_STORAGE_ACCOUNT)"
	@echo "  STATE_CONTAINER_NAME  = $(STATE_CONTAINER_NAME)"
	@echo "  STATE_KEY             = $(STATE_KEY)"
	@echo "  USE_AZUREAD_AUTH      = $(USE_AZUREAD_AUTH)"
	@echo "  APP_DIR               = $(APP_DIR)"
	@echo ""
	@echo "Versionen:"
	@echo "  Terraform: $$(terraform version 2>/dev/null | head -n 1 || echo 'nicht installiert')"
	@echo "  Azure CLI: $$(az version --output tsv --query '\"azure-cli\"' 2>/dev/null || echo 'nicht installiert')"
	@echo ""

# Prüfungen
check-login:
	@az account show --output none 2>/dev/null || \
		(echo "Azure CLI nicht eingeloggt. Bitte zuerst 'make azure-login' ausführen." && exit 1)

check-tfvars:
	@if [ ! -f "$(WORKING_DIR)/$(TFVARS_FILE)" ]; then \
		echo "Datei $(WORKING_DIR)/$(TFVARS_FILE) nicht gefunden."; \
		echo "Bitte kopieren: cp $(WORKING_DIR)/terraform.tfvars.example $(WORKING_DIR)/$(TFVARS_FILE)"; \
		exit 1; \
	fi

check-backend:
	@if [ -z "$(STATE_STORAGE_ACCOUNT)" ]; then \
		echo "STATE_STORAGE_ACCOUNT ist nicht gesetzt."; \
		echo "Entweder nach Bootstrap erzeugen: terraform -chdir=../bootstrap/terraform output -raw basic_vm_backend_env > .env.backend"; \
		echo "oder direkt übergeben: make init STATE_STORAGE_ACCOUNT=<dein-storage-account>"; \
		exit 1; \
	fi
	@if [ -z "$(STATE_CONTAINER_NAME)" ]; then \
		echo "STATE_CONTAINER_NAME ist nicht gesetzt. basic_vm_container_name im Bootstrap prüfen."; \
		exit 1; \
	fi

# Azure CLI Login
azure-login:
	@echo "Führe Azure CLI Login durch..."
	az login
	@echo "Aktuelle Subscription:"
	@az account show --output table

# Terraform-Code formatieren
fmt:
	$(TF) fmt -recursive

# Terraform mit Azure Remote Backend initialisieren
init: check-login check-backend
	@echo "Initialisiere Terraform mit Azure Remote Backend..."
	@echo "Storage Account: $(STATE_STORAGE_ACCOUNT) | Container: $(STATE_CONTAINER_NAME) | Key: $(STATE_KEY)"
	$(TF) init $(BACKEND_CONFIG)

# Terraform Backend neu konfigurieren
init-reconfigure: check-login check-backend
	@echo "Rekonfiguriere Azure Remote Backend..."
	$(TF) init -reconfigure $(BACKEND_CONFIG)

# Terraform-Konfiguration validieren
validate:
	$(TF) validate

# Terraform-Plan erstellen
plan: check-login check-tfvars init validate
	@echo "Erstelle Terraform-Plan ($(TFVARS_FILE))..."
	$(TF) plan -var-file="$(TFVARS_FILE)" -out="$(PLAN_FILE)"

# Kompletter Workflow: Format -> Init -> Validate -> Plan
prepare: fmt plan
	@echo "Workspace $(WORKSPACE_NAME) ist bereit für 'make apply'."

# Terraform-Plan ausführen
apply: check-login
	@if [ ! -f "$(WORKING_DIR)/$(PLAN_FILE)" ]; then \
		echo "Plan-Datei $(WORKING_DIR)/$(PLAN_FILE) nicht gefunden. Bitte zuerst 'make plan' ausführen."; \
		exit 1; \
	fi
	@echo "=================================================="
	@echo "WARNUNG: Terraform Apply für $(WORKSPACE_NAME)"
	@echo "Plan: $(WORKING_DIR)/$(PLAN_FILE)"
	@echo "=================================================="
	@printf "Möchten Sie fortfahren? [y/N] " && read ans && [ "$${ans:-N}" = "y" ]
	$(TF) apply "$(PLAN_FILE)"
	@rm -f "$(WORKING_DIR)/$(PLAN_FILE)"

# Infrastruktur zerstören (Destroy)
destroy: check-login check-tfvars
	@echo "=================================================="
	@echo "GEFAHR: Terraform Destroy für $(WORKSPACE_NAME)"
	@echo "Alle Ressourcen werden PERMANENT gelöscht!"
	@echo "=================================================="
	@printf "Sind Sie SICHER, dass Sie fortfahren möchten? [y/N] " && read ans && [ "$${ans:-N}" = "y" ]
	$(TF) destroy -var-file="$(TFVARS_FILE)"

# Terraform-Plan anzeigen
show:
	@if [ ! -f "$(WORKING_DIR)/$(PLAN_FILE)" ]; then \
		echo "Plan-Datei $(WORKING_DIR)/$(PLAN_FILE) nicht gefunden. Bitte zuerst 'make plan' ausführen."; \
		exit 1; \
	fi
	$(TF) show "$(PLAN_FILE)"

# Outputs anzeigen
output:
	$(TF) output

# Verwaltete Ressourcen auflisten
state list:
	@echo "Verwaltete Ressourcen in $(WORKSPACE_NAME):"
	$(TF) state list

# State mit Azure synchronisieren
refresh: check-login check-tfvars
	@echo "Synchronisiere State mit Azure-Infrastruktur..."
	$(TF) refresh -var-file="$(TFVARS_FILE)"

# Lokale Plan-Dateien bereinigen (State und Lockfile bleiben bewusst erhalten)
clean:
	@echo "Bereinige lokale Terraform-Plan-Dateien..."
	rm -f $(WORKING_DIR)/*.tfplan

# ------------------------------------------------------------------------------
# VM & App Deployment Targets
# ------------------------------------------------------------------------------

# Auf Abschluss von cloud-init warten
cloud-init-wait:
	@SSH_CMD="$$($(TF) output -raw ssh_command)"; \
	echo "Warte auf cloud-init Abschluss ($$SSH_CMD)..."; \
	$$SSH_CMD 'cloud-init status --wait'

# Container-Image aus ACR pullen und Compose-Stack starten/aktualisieren
deploy:
	@SSH_CMD="$$($(TF) output -raw ssh_command)"; \
	APP_URL="$$($(TF) output -raw app_url)"; \
	echo "Starte Remote-Deployment über $$SSH_CMD..."; \
	$$SSH_CMD '$(APP_DIR)/deploy.sh'; \
	echo ""; \
	echo "Deployment abgeschlossen. App-URL: $$APP_URL"

# SSH-Session zur VM öffnen
ssh:
	@SSH_CMD="$$($(TF) output -raw ssh_command)"; \
	exec $$SSH_CMD

# Live-Logs des Docker-Compose-Stacks auf der VM anzeigen
logs:
	@SSH_CMD="$$($(TF) output -raw ssh_command)"; \
	$$SSH_CMD 'cd $(APP_DIR) && docker compose logs -f --tail=100'
