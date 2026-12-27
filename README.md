# k8s-multicloud-gitops-resiliency-blueprint

[![CI](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/actions/workflows/ci.yml/badge.svg)](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/actions/workflows/ci.yml)
[![CodeQL](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/actions/workflows/codeql.yml/badge.svg)](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/actions/workflows/codeql.yml)
[![Security Scan](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/actions/workflows/security-scan.yml/badge.svg)](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/actions/workflows/security-scan.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

A production-shaped open-source blueprint for running a stateful distributed application across **AWS EKS** and **GCP GKE** without single-cloud vendor lock-in — and without slow DNS-TTL failover latency.

**Flux CD** keeps both clusters reconciled from one Git repository. **OPA/Rego** policies gate every workload before it can merge. A **geo-replicated Redis** layer paired with a health-check-driven failover controller shifts traffic in under a second. Everything is reproducible locally with **kind**, **Docker Compose**, and deterministic Python chaos trials.

> **Scope note:** Generic placeholder values only — no proprietary data, real cloud account/project IDs, or static credentials. See [`docs/architecture.md`](docs/architecture.md) for the full design rationale and availability math.

---

## Table of Contents

- [The Problem](#the-problem)
- [Architecture](#architecture)
- [Reference Benchmarks](#reference-benchmarks)
- [Repository Layout](#repository-layout)
- [Quickstart (Local & Multi-Cloud)](#quickstart-local--multi-cloud)
- [OPA Policy Guardrails](#opa-policy-guardrails)
- [Verification & Test Matrix](#verification--test-matrix)
- [CI/CD & Security Automation](#cicd--security-automation)
- [Roadmap & Contributing](#roadmap--contributing)
- [Security & License](#security--license)

---

## The Problem

- **Vendor lock-in:** A single-cloud architecture turns one cloud provider into a single point of failure.
- **DNS failover latency:** Classic DNS failover waits out TTLs (30–300s) plus resolver caching before traffic shifts.
- **Configuration drift:** Two manually managed clusters diverge within weeks, leaving the standby cluster broken when an incident strikes.

---

## Architecture

```mermaid
flowchart TB
    User([Users]) --> GLB["Global L7 Load Balancer"]
    GLB -->|primary 100%| EKS["AWS EKS · us-east-1<br/>Linux + Windows node groups"]
    GLB -->|standby 0%| GKE["GCP GKE · us-central1<br/>VPC-native · Linux + Windows pools"]
    Git["GitHub Repo<br/>(Single Source of Truth)"] --> FluxAWS["Flux CD · AWS"]
    Git --> FluxGCP["Flux CD · GCP"]
    FluxAWS --> EKS
    FluxGCP --> GKE
    EKS --> RedisP["Redis Primary<br/>StatefulSet"]
    RedisP -->|async replication ~25 ms| RedisR["Redis Replica<br/>StatefulSet"]
    RedisR --> GKE
    HC["Health Checks · 5s cadence"] --> GLB
    HC -.->|3 failures → promote replica<br/>+ shift traffic| GKE
    OPA["OPA / Rego CI Gates<br/>labels · PDB · NetworkPolicy · non-root"] -.->|CI gate| Git
```

- **Terraform (`terraform/`):** Modular `vpc`, `eks`, and `gke` stacks provisioning VPC-native GKE and mixed Linux/Windows EKS clusters from variables.
- **Flux CD (`clusters/`, `apps/`):** Per-cloud GitRepository + Kustomization overlays with readiness health checks.
- **OPA Policies (`policy/`):** 21 passing Rego tests enforcing labels, PDBs, bidirectional NetworkPolicies, and non-root containers.
- **Geo-Replicated Redis (`redis-geo/`):** Primary/replica StatefulSets, failover ConfigMap, stdlib simulator, and Docker Compose topology.
- **Chaos Verification (`scripts/`):** Deterministic failover trials asserting latency and zero-data-loss SLOs.

---

## Reference Benchmarks

Simulated chaos verification across **20 deterministic trials × 1,000 writes** (`scripts/chaos-verify.py`, seed base `42`). Full report: [`docs/sample-failover-report.md`](docs/sample-failover-report.md).

| Metric | Value | SLO Target |
| --- | --- | --- |
| Failover latency (min / mean) | 404 ms / 510.9 ms | — |
| Failover latency (p50 / p95) | 508.5 ms / 597.6 ms | — |
| Failover latency (**p99**) | **607.5 ms** | `< 1,000 ms` ✓ |
| Failover latency (max) | 610 ms | — |
| Availability (30-day window, 1 failover) | **0.99999976** | `≥ 0.9999` ✓ |
| Lost writes / missing keys after failover | **0 / 0** | `0` ✓ |

*Note: Table reflects deterministic failover pipeline simulation (detection + promotion + traffic shift). See live-cluster failover verification below for running against real clusters.*

---

## Repository Layout

```text
├── terraform/
│   ├── modules/{vpc,gke,eks}/   # Reusable infrastructure modules
│   ├── aws/                     # AWS root stack (VPC + EKS)
│   └── gcp/                     # GCP root stack (GKE)
├── policy/                      # OPA/Rego policies + 21 *_test.rego tests
├── clusters/{aws,gcp}/          # Flux GitRepository + Kustomization definitions
├── apps/
│   ├── base/                    # Deployment, Service, PDB, NetworkPolicy, HPA, Windows pod
│   ├── overlays/{aws,gcp}/      # Cloud/region overlays
│   └── redis/                   # Flux HelmRelease for Redis
├── redis-geo/
│   ├── simulator/               # Pure-Python geo-replication simulator
│   ├── k8s/                     # Primary/replica StatefulSets + failover ConfigMap
│   └── docker-compose.yml       # Real primary/replica Redis lab
├── scripts/                     # chaos-verify.py & failover-check.sh
├── tests/                       # Python unittest suite (simulator, chaos, YAML, Terraform)
├── kind/kind-config.yaml        # Local multi-cluster kind config
├── docs/architecture.md         # Design rationale & availability math
└── .github/workflows/           # CI, CodeQL, Trivy/Gitleaks security scan, PR review
```

---

## Quickstart (Local & Multi-Cloud)

### 1. Geo-Replication & Chaos Simulation (Zero Infra Needed)

```bash
git clone https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint.git
cd k8s-multicloud-gitops-resiliency-blueprint
python3 redis-geo/simulator/redis_geo_sim.py --scenario failover --writes 1000
bash scripts/failover-check.sh --trials 20 --writes 1000
```

### 2. Real Redis Replication with Docker Compose

```bash
docker compose -f redis-geo/docker-compose.yml up -d
docker compose -f redis-geo/docker-compose.yml exec redis-replica redis-cli info replication
docker compose -f redis-geo/docker-compose.yml run --rm simulator
docker compose -f redis-geo/docker-compose.yml down -v
```

### 3. Local Two-Cluster Kubernetes with kind

```bash
make kind-up                                  # creates kind-multicloud-aws & kind-multicloud-gcp
kubectl --context kind-multicloud-aws apply -k apps/overlays/aws
kubectl --context kind-multicloud-gcp apply -k apps/overlays/gcp
kubectl --context kind-multicloud-aws get pods -n demo
make kind-down
```

### 4. Provision Live AWS EKS & GCP GKE Clusters

```bash
# AWS EKS
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform plan && terraform apply
aws eks update-kubeconfig --name multicloud-eks --region us-east-1

# GCP GKE
cd ../gcp
cp terraform.tfvars.example terraform.tfvars
terraform init && terraform plan && terraform apply
gcloud container clusters get-credentials multicloud-gke --region us-central1
```

Bootstrap Flux CD on each cluster:

```bash
flux bootstrap github --owner=<your-github-user> \
  --repository=k8s-multicloud-gitops-resiliency-blueprint \
  --branch=main --path=clusters/aws --personal
# Repeat with --path=clusters/gcp against your GKE kubeconfig context
```

---

## OPA Policy Guardrails

| Policy File | Enforced Rule |
| --- | --- |
| `policy/labels.rego` | Requires `app.kubernetes.io/name`, `app.kubernetes.io/part-of`, `environment`, `team` |
| `policy/pdb.rego` | Requires matching PodDisruptionBudget with `minAvailable` or `maxUnavailable` for multi-replica Deployments |
| `policy/networkpolicy.rego` | Requires NetworkPolicy with both `Ingress` and `Egress` policyTypes selecting every Deployment |
| `policy/security.rego` | Enforces `runAsNonRoot`, no privileged containers, no privilege escalation, read-only rootfs (Windows pods explicitly exempted) |

---

## Verification & Test Matrix

Run everything locally with `make test && make chaos && make validate`:

| Suite | Command | Expected |
| --- | --- | --- |
| Terraform fmt | `terraform fmt -check -recursive terraform/` | Clean |
| Terraform validate | `terraform init -backend=false && terraform validate` (aws + gcp) | Valid |
| OPA policy tests | `opa test policy/ -v` | 21/21 passing |
| OPA manifest eval | `opa eval data.blueprint.*.deny` against base + overlays | 0 violations |
| Python tests | `python3 -m unittest discover -s tests -v` | 28/28 passing |
| Chaos gate | `bash scripts/failover-check.sh --trials 20 --writes 1000` | PASS (p99 < 1s) |

---

## CI/CD & Security Automation

- **CI (`.github/workflows/ci.yml`):** Terraform fmt/validate, OPA fmt/test/eval, Python unit + chaos failover trials, and YAML manifest validation.
- **CodeQL (`.github/workflows/codeql.yml`):** Static analysis for Python and GitHub Actions.
- **Security Scan (`.github/workflows/security-scan.yml`):** Trivy Terraform/Kubernetes misconfiguration & secret scanning (SARIF upload), Gitleaks secret scan, and PR Dependency Review.
- **PR Review & Hygiene (`.github/workflows/pr-review.yml`):** Conventional PR title enforcement, automated path labels (`terraform`, `policy`, `kubernetes`, `python`), and PR summary comment.
- **Dependabot (`.github/dependabot.yml`):** Weekly updates for Terraform AWS/GCP stacks, Docker, and GitHub Actions.

---

## Roadmap & Contributing

Contributions are welcome! Explore [open issues](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/issues) and [`good first issue`](https://github.com/RohitKarra/k8s-multicloud-gitops-resiliency-blueprint/issues?q=is%3Aopen+is%3Aissue+label%3A%22good+first+issue%22) items, including:
- Azure AKS third-cloud Terraform module & Flux overlay
- Automated `kubeconform` / Kubernetes schema validation in CI
- Prometheus + Grafana SLO burn-rate dashboard for failover drills
- Split-brain fencing and Redis Sentinel / Valkey failover simulation

See [CONTRIBUTING.md](CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) to get started.

---

## Security & License

- **Security:** See [SECURITY.md](SECURITY.md) for responsible disclosure instructions.
- **License:** MIT — see [LICENSE](LICENSE).
