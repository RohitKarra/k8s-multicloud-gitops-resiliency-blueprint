# Convenience targets. Requires: terraform, opa, kubectl, kind, python3.
# Docker is only needed for the docker-compose / kind targets.

.PHONY: fmt validate test sim chaos kind-up kind-down clean

fmt: ## Format Terraform and Rego
	terraform fmt -recursive terraform/
	opa fmt -w policy/

validate: ## Validate both Terraform root modules
	cd terraform/aws && terraform init -backend=false && terraform validate
	cd terraform/gcp && terraform init -backend=false && terraform validate

test: ## Run all tests (OPA + Python unit/integration)
	opa test policy/ -v
	python3 -m unittest discover -s tests -v

sim: ## Run the geo-replication simulation (all scenarios)
	python3 redis-geo/simulator/redis_geo_sim.py --scenario normal --writes 1000
	python3 redis-geo/simulator/redis_geo_sim.py --scenario failover --writes 1000
	python3 redis-geo/simulator/redis_geo_sim.py --scenario partition --writes 1000

chaos: ## Run chaos/failover verification and produce reports/
	bash scripts/failover-check.sh --trials 20 --writes 1000

kind-up: ## Create two local kind clusters (aws + gcp stand-ins)
	kind create cluster --config kind/kind-config.yaml --name multicloud-aws
	kind create cluster --config kind/kind-config.yaml --name multicloud-gcp

kind-down: ## Delete the local kind clusters
	kind delete cluster --name multicloud-aws
	kind delete cluster --name multicloud-gcp

clean: ## Remove generated artefacts
	rm -rf reports/ __pycache__ redis-geo/simulator/__pycache__ tests/__pycache__ scripts/__pycache__
