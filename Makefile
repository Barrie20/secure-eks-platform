# Makefile - single entry point for every common workflow.
# Rule: if you run the same command twice, it lives here.

SHELL            := /bin/bash
.DEFAULT_GOAL    := help
PROJECT          := secure-eks-platform
ENV              ?= dev
AWS_REGION       ?= us-east-1
CLUSTER_NAME     := $(PROJECT)-$(ENV)
IMAGE_NAME       := $(PROJECT)/sample-api
IMAGE_TAG        ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo dev)
KIND_CLUSTER     := $(PROJECT)-local

.PHONY: help
help: ## Show this help
	@awk 'BEGIN{FS":.*?## "} /^[a-zA-Z0-9_.-]+:.*?## / {printf "  \033[36m%-22s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# --- Local dev -------------------------------------------------------------

.PHONY: local-up
local-up: ## Create a kind cluster with 1 control-plane + 2 workers
	kind create cluster --name $(KIND_CLUSTER) --config scripts/kind-config.yaml
	kubectl cluster-info --context kind-$(KIND_CLUSTER)

.PHONY: local-down
local-down: ## Destroy the kind cluster
	kind delete cluster --name $(KIND_CLUSTER)

.PHONY: platform-install
platform-install: ## Install cluster-level platform components (local)
	bash scripts/install-platform.sh

.PHONY: app-build
app-build: ## Build the sample app container
	docker build -t $(IMAGE_NAME):$(IMAGE_TAG) ./app

.PHONY: app-load
app-load: ## Load the image into the kind cluster
	kind load docker-image $(IMAGE_NAME):$(IMAGE_TAG) --name $(KIND_CLUSTER)

.PHONY: app-deploy
app-deploy: ## Helm install/upgrade the app in the local cluster
	helm upgrade --install sample-api ./helm/sample-api \
	  --namespace workloads --create-namespace \
	  --set image.repository=$(IMAGE_NAME) \
	  --set image.tag=$(IMAGE_TAG)

.PHONY: port-forward
port-forward: ## Port-forward Grafana (3000) and the app (8080)
	@bash scripts/port-forward.sh

# --- Tests and quality -----------------------------------------------------

.PHONY: test
test: ## Run unit tests with coverage
	cd app && pytest --cov=src --cov-report=term-missing --cov-fail-under=80

.PHONY: lint
lint: ## Run all linters
	ruff check app
	black --check app
	yamllint .
	hadolint app/Dockerfile
	shellcheck scripts/*.sh

.PHONY: sast
sast: ## Run SAST (Bandit)
	bandit -q -r app/src

.PHONY: iac-scan
iac-scan: ## Run Terraform validation and security scans
	cd terraform/environments/$(ENV) && terraform fmt -check -recursive && terraform init -backend=false && terraform validate
	tfsec terraform/
	checkov -d terraform/ --quiet --compact

.PHONY: image-scan
image-scan: ## Scan the locally-built image with Trivy
	trivy image --severity HIGH,CRITICAL --exit-code 1 --ignore-unfixed $(IMAGE_NAME):$(IMAGE_TAG)

.PHONY: sbom
sbom: ## Generate SBOM in CycloneDX format
	syft $(IMAGE_NAME):$(IMAGE_TAG) -o cyclonedx-json > sbom-$(IMAGE_TAG).json

# --- AWS -------------------------------------------------------------------

.PHONY: tf-bootstrap
tf-bootstrap: ## One-time: create S3 bucket + DynamoDB table for tf state
	bash scripts/tf-bootstrap.sh

.PHONY: aws-up
aws-up: ## Provision the environment in AWS
	cd terraform/environments/$(ENV) && terraform init && terraform apply -auto-approve

.PHONY: aws-down
aws-down: ## Destroy the environment in AWS
	cd terraform/environments/$(ENV) && terraform destroy -auto-approve

.PHONY: kubeconfig
kubeconfig: ## Update kubeconfig for the EKS cluster
	aws eks update-kubeconfig --region $(AWS_REGION) --name $(CLUSTER_NAME)

.PHONY: gitops-bootstrap
gitops-bootstrap: ## Install Argo CD and the App-of-Apps root
	kubectl apply -n argocd -k gitops/bootstrap

# --- Hygiene ---------------------------------------------------------------

.PHONY: precommit
precommit: ## Install pre-commit hooks locally
	pre-commit install
	pre-commit run --all-files

.PHONY: clean
clean: ## Remove local build artifacts
	rm -f sbom-*.json trivy-*.json *.sarif
	find . -type d -name __pycache__ -exec rm -rf {} +
