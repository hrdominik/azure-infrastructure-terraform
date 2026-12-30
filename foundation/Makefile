-include .env
# Lokaler Terraform-Workflow fuer die gemeinsame Azure Container Registry
# Terraform-State liegt remote im ueber bootstrap bereitgestellten Blob Container.

### Konfiguration ###
# Backendwerte werden aus bootstrap exportiert; lokale Stackwerte liegen in .env.
-include .env
-include .env.backend

WORKSPACE_NAME ?= foundation
WORKING_DIR    ?= terraform
TFVARS_FILE    ?= terraform.tfvars
PLAN_FILE      ?= $(WORKSPACE_NAME).tfplan

# Azure Remote State (erstellt ueber ../bootstrap)
STATE_RG_NAME         ?= VSEDHRRGTFS001
STATE_STORAGE_ACCOUNT ?=
STATE_CONTAINER_NAME  ?= vsedhrcntfdn001
STATE_KEY             ?= $(WORKSPACE_NAME).tfstate
USE_AZUREAD_AUTH      ?= true

BACKEND_CONFIG := -backend-config="resource_group_name=$(STATE_RG_NAME)" \
                  -backend-config="storage_account_name=$(STATE_STORAGE_ACCOUNT)" \
                  -backend-config="container_name=$(STATE_CONTAINER_NAME)" \
                  -backend-config="key=$(STATE_KEY)" \
                  -backend-config="use_azuread_auth=$(USE_AZUREAD_AUTH)"

TF := terraform -chdir=$(WORKING_DIR)

.PHONY: help check-login check-tfvars check-backend azure-login fmt init init-reconfigure validate plan prepare apply destroy show output state list refresh clean

help:
	@echo "=================================================="
	@echo "foundation - Shared Azure Container Registry"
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
	@echo "  make destroy          - Registry und Resource Group zerstoeren (VORSICHT!)"
	@echo "  make show             - Aktuellen Terraform-Plan anzeigen"
	@echo "  make output           - Terraform-Outputs anzeigen"
	@echo "  make state / list     - Verwaltete Ressourcen auflisten"
	@echo "  make refresh          - Remote State mit Azure synchronisieren"
	@echo "  make clean            - Lokale Plan-Dateien bereinigen (State bleibt erhalten)"
	@echo ""
	@echo "Konfiguration:"
	@echo "  WORKSPACE_NAME        = $(WORKSPACE_NAME)"
	@echo "  WORKING_DIR           = $(WORKING_DIR)"
	@echo "  TFVARS_FILE           = $(TFVARS_FILE)"
	@echo "  PLAN_FILE             = $(PLAN_FILE)"
	@echo "  STATE_RG_NAME         = $(STATE_RG_NAME)"
	@echo "  STATE_STORAGE_ACCOUNT = $(STATE_STORAGE_ACCOUNT)"
	@echo "  STATE_CONTAINER_NAME  = $(STATE_CONTAINER_NAME)"
	@echo "  STATE_KEY             = $(STATE_KEY)"
	@echo "  USE_AZUREAD_AUTH      = $(USE_AZUREAD_AUTH)"
	@echo ""
	@echo "Versionen:"
	@echo "  Terraform: $$(terraform version 2>/dev/null | head -n 1 || echo 'nicht installiert')"
	@echo "  Azure CLI: $$(az version --output tsv --query '\"azure-cli\"' 2>/dev/null || echo 'nicht installiert')"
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
	$(TF) plan -var-file="$(TFVARS_FILE)" -out="$(PLAN_FILE)"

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
	@echo "Die gemeinsame Registry und ihre Images werden geloescht!"
	@echo "=================================================="
	@printf "Sind Sie SICHER, dass Sie fortfahren moechten? [y/N] " && read ans && [ "$${ans:-N}" = "y" ]
	$(TF) destroy -var-file="$(TFVARS_FILE)"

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
	$(TF) refresh -var-file="$(TFVARS_FILE)"

clean:
	@echo "Bereinige lokale Terraform-Plan-Dateien..."
	rm -f $(WORKING_DIR)/*.tfplan