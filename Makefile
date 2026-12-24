# Local workflow on Floci. Every target that talks to an API goes through scripts/tf.sh or
# tests/integration/lib.sh, which pin dummy credentials and localhost endpoints.
#
#   make up all smoke      bring everything up and check it
#   make test              static checks and module unit tests (no Floci needed)
#   make down              throw Floci away

SHELL := /usr/bin/env bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

TF      := scripts/tf.sh local
ENV     ?= dev
VERSION ?= 0.1.0
MODULES := $(sort $(wildcard modules/*))
STACKS  := $(sort $(wildcard stacks/*))
# Pinned by digest: a tag can be moved to another image. Keep it the same as in ci.yml.
TRIVY   := aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36
GOIMAGE := golang:1.27.5-alpine3.24

export TF_CLI_ARGS ?= -no-color

.PHONY: help
help: ## List targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-16s %s\n", $$1, $$2}'

# --- Floci -----------------------------------------------------------------------

.PHONY: up down
up: ## Start Floci (pinned), wait until healthy and save its CA certificate
	docker compose up -d --wait
	scripts/fetch-ca.sh

# Floci starts ECS tasks and its registry as sibling containers on the aps-floci network.
# Compose cannot remove that network while they are attached, so it goes last, by hand.
down: ## Stop Floci and remove its containers, volumes, network and local state files
	docker compose down -v --remove-orphans
	docker ps -aq --filter label=floci=true | xargs -r docker rm -f
	docker volume ls -q --filter label=floci=true | xargs -r docker volume rm
	docker network ls -q --filter name=^aps-floci$$ | xargs -r docker network rm
	scripts/clean-local.sh

# --- Landing zone ------------------------------------------------------------------

.PHONY: bootstrap organization log-archive baselines landing-zone
bootstrap: ## 00: management state bucket
	scripts/bootstrap.sh local

organization: ## 10: organization, SCPs, Identity Center
	$(TF) 10-organization -- init -reconfigure >/dev/null
	$(TF) 10-organization -- apply -auto-approve
	scripts/export-org.sh local

log-archive: ## 11: organization trail and log-archive bucket
	$(TF) 11-log-archive -- init -reconfigure >/dev/null
	$(TF) 11-log-archive -- apply -auto-approve

baselines: ## 20: state bucket, GitHub OIDC roles and budgets in every member account
	for acct in shared dev prod; do \
	  $(TF) 20-account-baseline $$acct -- init -reconfigure >/dev/null; \
	  $(TF) 20-account-baseline $$acct -- apply -auto-approve; \
	done

landing-zone: bootstrap organization log-archive baselines ## 00-20 in order

# --- Service platform ------------------------------------------------------------------

.PHONY: shared-services platform secrets image app all
shared-services: ## 30: ECR in shared-services
	$(TF) 30-shared-services -- init -reconfigure >/dev/null
	$(TF) 30-shared-services -- apply -auto-approve

platform: ## 40: network, ECS cluster and shared ALB for ENV
	$(TF) 40-platform $(ENV) -- init -reconfigure >/dev/null
	$(TF) 40-platform $(ENV) -- apply -auto-approve

secrets: ## Give empty service secrets in ENV a random value (stand-in for rotation)
	scripts/seed-secrets.sh $(ENV)

image: ## Build the app and push VERSION to the Floci registry
	scripts/push-image.sh $(VERSION)

app: ## 50: deploy VERSION of the example app to ENV
	$(TF) 50-app $(ENV) -- init -reconfigure >/dev/null
	$(TF) 50-app $(ENV) -- apply -auto-approve -var image_tag=$(VERSION)

all: landing-zone shared-services platform secrets image app ## Everything, in order

.PHONY: destroy-app destroy-platform
destroy-app: ## Destroy 50 for ENV
	$(TF) 50-app $(ENV) -- destroy -auto-approve -var image_tag=$(VERSION)

destroy-platform: destroy-app ## Destroy 50 and 40 for ENV
	$(TF) 40-platform $(ENV) -- destroy -auto-approve

# --- Checks ------------------------------------------------------------------------------

.PHONY: smoke drift
smoke: ## Integration checks against the running stack
	tests/integration/landing_zone.sh
	tests/integration/platform.sh $(ENV) $(VERSION)
	tests/integration/github_oidc.sh $(ENV)

drift: ## Fail if any applied stack would change
	$(TF) 10-organization -- plan -detailed-exitcode -lock=false >/dev/null
	$(TF) 11-log-archive -- plan -detailed-exitcode -lock=false >/dev/null
	for acct in shared dev prod; do $(TF) 20-account-baseline $$acct -- plan -detailed-exitcode -lock=false >/dev/null; done
	$(TF) 30-shared-services -- plan -detailed-exitcode -lock=false >/dev/null
	$(TF) 40-platform $(ENV) -- plan -detailed-exitcode -lock=false >/dev/null
	$(TF) 50-app $(ENV) -- plan -detailed-exitcode -lock=false -var image_tag=$(VERSION) >/dev/null
	@echo "no drift"

.PHONY: test fmt validate lint scan unit app-test
test: fmt validate lint scan unit app-test ## All static checks and unit tests

fmt: ## terraform fmt check
	terraform fmt -check -recursive

# Stacks call every module, so validating stacks validates the modules in context. (A module
# that needs an aliased provider, like org-trail, cannot be validated on its own.)
validate: ## terraform validate every stack (and through them every module)
	for d in $(STACKS); do \
	  export TF_DATA_DIR="$(CURDIR)/.build/validate/$$(basename $$d)"; \
	  (cd $$d && terraform init -backend=false -input=false >/dev/null && terraform validate) || exit 1; \
	done

lint: ## tflint with the AWS ruleset
	tflint --init --config "$(CURDIR)/.tflint.hcl"
	tflint --recursive --config "$(CURDIR)/.tflint.hcl"

scan: ## Trivy misconfiguration scan (HIGH and CRITICAL fail)
	docker run --rm -v "$(CURDIR)":/src:ro -w /src $(TRIVY) config --exit-code 1 --severity HIGH,CRITICAL --skip-dirs .build .

unit: ## terraform test for every module (mocked provider, no network)
	for m in $(MODULES); do \
	  echo "== $$m"; \
	  export TF_DATA_DIR="$(CURDIR)/.build/test/$$(basename $$m)"; \
	  (cd $$m && terraform init -backend=false -input=false >/dev/null && terraform test) || exit 1; \
	done

app-test: ## gofmt, go vet and go test for the app (in Docker)
	docker run --rm -v "$(CURDIR)/app":/src -w /src $(GOIMAGE) sh -c 'test -z "$$(gofmt -l .)" && go vet ./... && go test -count=1 ./...'
