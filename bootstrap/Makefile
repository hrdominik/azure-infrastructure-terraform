# Lokaler Terraform-Workflow für den Remote-State-Bootstrap (Storage Account + Container)
# Hinweis: Dieser Bootstrap-Stack nutzt bewusst lokalen State (terraform/terraform.tfstate).

### Konfiguration ###
WORKSPACE_NAME ?= bootstrap
WORKING_DIR    ?= terraform
TFVARS_FILE    ?= terraform.tfvars
PLAN_FILE      ?= $(WORKSPACE_NAME).tfplan

TF := terraform -chdir=$(WORKING_DIR)

.PHONY: help check-login check-tfvars azure-login fmt init validate plan prepare apply destroy show output state list refresh clean

help:
	@echo "=================================================="
	@echo "bootstrap - Azure Remote State Storage Account"
	@echo "Workspace: $(WORKSPACE_NAME) ($(WORKING_DIR))"
	@echo "=================================================="
	@echo ""
	@echo "Verfügbare Commands:"
	@echo "  make azure-login  - Azure CLI Login durchführen"
	@echo "  make fmt          - Terraform-Code formatieren"
	@echo "  make init         - Terraform initialisieren (lokaler State)"
	@echo "  make validate     - Terraform-Konfiguration validieren"
	@echo "  make plan         - Terraform-Plan erstellen ($(PLAN_FILE))"
	@echo "  make prepare      - Vollständiger Workflow: Format -> Init -> Validate -> Plan"
	@echo "  make apply        - Gespeicherten Terraform-Plan ausführen"
	@echo "  make destroy      - Bootstrap-Ressourcen zerstören (VORSICHT! Löscht alle Remote States!)"
	@echo "  make show         - Aktuellen Terraform-Plan anzeigen"
	@echo "  make output       - Terraform-Outputs anzeigen (inkl. Backend-Werte für Projekte)"
	@echo "  make state / list - Verwaltete Ressourcen auflisten"
	@echo "  make refresh      - Lokalen State mit Azure synchronisieren"
	@echo "  make clean        - Lokale Plan-Dateien bereinigen (State bleibt erhalten)"
	@echo ""

check-login:
	@az account show --output none 2>/dev/null || \
		(echo "Azure CLI nicht eingeloggt. Bitte zuerst 'make azure-login' ausführen." && exit 1)

check-tfvars:
	@if [ ! -f "$(WORKING_DIR)/$(TFVARS_FILE)" ]; then \
		echo "Datei $(WORKING_DIR)/$(TFVARS_FILE) nicht gefunden."; \
		echo "Bitte kopieren: cp $(WORKING_DIR)/terraform.tfvars.example $(WORKING_DIR)/$(TFVARS_FILE)"; \
		exit 1; \
	fi

azure-login:
	@echo "Führe Azure CLI Login durch..."
	az login
	@echo "Aktuelle Subscription:"
	@az account show --output table

fmt:
	$(TF) fmt -recursive

init:
	@echo "Initialisiere Terraform in $(WORKING_DIR) (lokaler State)..."
	$(TF) init

validate:
	$(TF) validate

plan: check-login check-tfvars init validate
	@echo "Erstelle Terraform-Plan ($(TFVARS_FILE))..."
	$(TF) plan -var-file="$(TFVARS_FILE)" -out="$(PLAN_FILE)"

prepare: fmt plan
	@echo "Bootstrap ist bereit für 'make apply'."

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

destroy: check-login check-tfvars
	@echo "=================================================="
	@echo "GEFAHR: Terraform Destroy für $(WORKSPACE_NAME)"
	@echo "ACHTUNG: Der Remote-State-Storage-Account und ALLE"
	@echo "Projekt-Container werden PERMANENT gelöscht!"
	@echo "=================================================="
	@printf "Sind Sie SICHER, dass Sie fortfahren möchten? [y/N] " && read ans && [ "$${ans:-N}" = "y" ]
	$(TF) destroy -var-file="$(TFVARS_FILE)"

show:
	@if [ ! -f "$(WORKING_DIR)/$(PLAN_FILE)" ]; then \
		echo "Plan-Datei $(WORKING_DIR)/$(PLAN_FILE) nicht gefunden. Bitte zuerst 'make plan' ausführen."; \
		exit 1; \
	fi
	$(TF) show "$(PLAN_FILE)"

output:
	$(TF) output

state list:
	@echo "Verwaltete Ressourcen in $(WORKSPACE_NAME):"
	$(TF) state list

refresh: check-login check-tfvars
	@echo "Synchronisiere State mit Azure-Infrastruktur..."
	$(TF) refresh -var-file="$(TFVARS_FILE)"

clean:
	@echo "Bereinige lokale Terraform-Plan-Dateien..."
	rm -f $(WORKING_DIR)/*.tfplan
