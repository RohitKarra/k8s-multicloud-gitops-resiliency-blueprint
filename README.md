# k8s-multicloud-gitops-resiliency-blueprint

A production-shaped blueprint for running a stateful distributed application
across **AWS EKS** and **GCP GKE** without single-cloud vendor lock-in —
and without the DNS-failover latency that usually comes with it.

Flux CD keeps both clusters reconciled from one Git repository. OPA/Rego
policies gate every workload before it can be applied. A geo-replicated
Redis layer with a health-check-driven failover controller shifts traffic
in under a second. Everything is reproducible locally with kind and
Docker Compose.

> **Scope note:** this is a reference blueprint with generic example
> values only. It contains no proprietary data, no real account or project
> IDs, and no credentials. See [`docs/architecture.md`](docs/architecture.md)
> for the design rationale.

## The problem

- **Vendor lock-in:** a single-cloud deployment makes the cloud provider a
  single point of failure — and of pricing power.
- **DNS failover latency:** classic multi-cloud failover waits out DNS TTLs
  (30–300s) plus client-side resolver caching before traffic actually moves.
- **Drift:** two clusters managed by hand diverge within weeks; the
  "standby" cluster is never actually ready when you need it.

## The solution

```mermaid
flowchart TB
    User([Users]) --> GLB["Global L7 Load Balancer"]
    GLB -->|primary 100%| EKS["AWS EKS · us-east-1<br/>Linux + Windows node groups"]
    GLB -->|standby 0%| GKE["GCP GKE · us-central1<br/>VPC-native · Linux + Windows pools"]
    Git["GitHub repo<br/>(this repo)"] --> FluxAWS["Flux CD · AWS"]
    Git --> FluxGCP["Flux CD · GCP"]
    FluxAWS --> EKS
    FluxGCP --> GKE
    EKS --> RedisP["Redis primary<br/>StatefulSet"]
    RedisP -->|async replication ~25 ms| RedisR["Redis replica<br/>StatefulSet"]
    RedisR --> GKE
    HC["Health checks · 5s cadence"] --> GLB
    HC -.->|3 failures → promote replica<br/>+ shift traffic| GKE
    OPA["OPA / Rego gates<br/>labels · PDB · NetworkPolicy · non-root"] -.->|CI gate| Git
```

- **Terraform** (`terraform/`): modular stacks — `vpc`, `eks`, `gke` —
  provisioning a VPC-native GKE cluster and a mixed Linux/Windows EKS
  cluster from variables. No hardcoded credentials or account IDs.
- **Flux CD** (`clusters/`, `apps/`): one GitRepository + Kustomization per
  cloud, with per-region overlays and health checks that gate readiness.
- **OPA policies** (`policy/`): mandatory labels, PodDisruptionBudgets,
  NetworkPolicies (Ingress + Egress), and non-root containers — 21 tests,
  all passing.
- **Geo-replicated Redis** (`redis-geo/`): primary/replica StatefulSets, a
  failover ConfigMap, a pure-Python simulator, and a Docker Compose
  topology that runs the real thing locally.
- **Chaos verification** (`scripts/`): deterministic failover trials that
  assert the SLOs and emit a report (`reports/failover-report.md`).

## Benchmarks

Simulated chaos verification, 20 deterministic trials × 1,000 writes
(`scripts/chaos-verify.py`, seed base 42). Full report:
[`docs/sample-failover-report.md`](docs/sample-failover-report.md).

| Metric | Value | Target |
|---|---|---|
| Failover latency, min | 404 ms | — |
| Failover latency, mean | 510.9 ms | — |
| Failover latency, p50 | 508.5 ms | — |
| Failover latency, p95 | 597.6 ms | — |
| Failover latency, **p99** | **607.5 ms** | < 1,000 ms ✅ |
| Failover latency, max | 610 ms | — |
| Availability (30-day window, 1 failover) | **0.99999976** | ≥ 0.9999 ✅ |
| Lost writes / missing keys after failover | **0 / 0** | 0 ✅ |

These are **simulation** results for the failover pipeline (detection +
promotion + traffic shift), not measurements of a live cloud failover.
The live-cluster procedure is in [Running against real clusters](#running-against-real-clusters).

## Repository layout

```
.
├── terraform/
│   ├── modules/{vpc,gke,eks}/   # main.tf, variables.tf, outputs.tf each
│   ├── aws/                     # root module: vpc + eks
│   └── gcp/                     # root module: gke
├── policy/                      # Rego policies + *_test.rego (21 tests)
├── clusters/{aws,gcp}/          # Flux GitRepository + Kustomization per cloud
├── apps/
│   ├── base/                    # demo app: Deployment, Service, PDB,
│   │                            # NetworkPolicy, HPA, Windows workload
│   ├── overlays/{aws,gcp}/      # per-region replicas + cloud/region labels
│   └── redis/                   # Flux HelmRelease for the Redis layer
├── redis-geo/
│   ├── simulator/               # redis_geo_sim.py (stdlib only)
│   ├── k8s/                     # primary/replica StatefulSets + failover ConfigMap
│   └── docker-compose.yml       # real primary/replica Redis + simulator
├── scripts/
│   ├── chaos-verify.py          # failover trials → reports/
│   └── failover-check.sh        # chaos gate + optional live-cluster checks
├── tests/                       # Python unittest: simulator, chaos, YAML, Terraform
├── kind/kind-config.yaml        # local kind cluster config
├── docs/architecture.md         # design rationale, availability math
└── .github/workflows/ci.yml     # Terraform, OPA, Python, YAML jobs
```

## Quickstart

### 1. Geo-replication simulation (no Docker, no cluster)

```bash
python3 redis-geo/simulator/redis_geo_sim.py --scenario failover --writes 1000
bash scripts/failover-check.sh --trials 20 --writes 1000   # writes reports/
```

### 2. Real Redis replication with Docker Compose (Mac / any Docker host)

```bash
docker compose -f redis-geo/docker-compose.yml up -d
docker compose -f redis-geo/docker-compose.yml exec redis-replica redis-cli info replication
docker compose -f redis-geo/docker-compose.yml run --rm simulator
docker compose -f redis-geo/docker-compose.yml down -v
```

### 3. Local Kubernetes with kind (Mac / any Docker host)

```bash
make kind-up                                  # two clusters: multicloud-aws, multicloud-gcp
kubectl --context kind-multicloud-aws apply -k apps/overlays/aws
kubectl --context kind-multicloud-gcp apply -k apps/overlays/gcp
kubectl --context kind-multicloud-aws get pods -n demo
make kind-down
```

### 4. Provision the real clusters

```bash
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars   # fill in your own values
terraform init && terraform plan && terraform apply
aws eks update-kubeconfig --name multicloud-eks --region us-east-1

cd ../gcp
cp terraform.tfvars.example terraform.tfvars   # fill in your own project id
terraform init && terraform plan && terraform apply
gcloud container clusters get-credentials multicloud-gke --region us-central1
```

Then bootstrap Flux in each cluster (replace the repo URL if you forked):

```bash
flux bootstrap github --owner=RohitKarra \
  --repository=k8s-multicloud-gitops-resiliency-blueprint \
  --branch=main --path=clusters/aws --personal
# repeat with --path=clusters/gcp using the GCP kubeconfig context
```

### Running against real clusters

After Flux is bootstrapped, re-run the failover gate — it will also check
live Flux readiness when a cluster is reachable:

```bash
bash scripts/failover-check.sh --trials 20 --writes 1000
```

To exercise a real failover, scale the AWS demo Deployment to 0 and watch
the GCP Kustomization report Ready while traffic shifts; the procedure and
expected timings are in [`docs/architecture.md`](docs/architecture.md).

## Tests

| Suite | Command | Result (this repo) |
|---|---|---|
| Terraform fmt | `terraform fmt -check -recursive terraform/` | ✅ clean |
| Terraform validate | `terraform init -backend=false && terraform validate` (aws + gcp) | ✅ both valid |
| OPA policy tests | `opa test policy/ -v` | ✅ 21/21 |
| OPA eval on manifests | `opa eval data.blueprint.*.deny` on `apps/base` and both built overlays | ✅ no violations |
| Python unit + integration | `python3 -m unittest discover -s tests -v` | ✅ 28/28 |
| YAML manifests | `tests/test_yaml_manifests.py` (parse + labels + PDB + Flux paths) | ✅ included above |
| Kustomize build | `kubectl kustomize apps/overlays/{aws,gcp}` | ✅ both build |
| Chaos / failover | `bash scripts/failover-check.sh` | ✅ PASS (p99 607.5 ms) |

Run everything with `make test && make chaos && make validate`.

**Not tested in this environment (no Docker, no cluster):** `docker compose`
startup and replication, `kind` cluster creation, `kubectl apply` against a
live API server (kubectl's client dry-run needs server discovery), and
`terraform apply` against real AWS/GCP accounts. All four are documented
above and run on a Docker-equipped Mac; see [Steps that must run on the
user's Mac](#steps-that-must-run-on-the-users-mac).

## Steps that must run on the user's Mac

Docker is installed on the Mac but not in this Linux VM, so these steps
were verified by construction only and must run there:

1. `docker compose -f redis-geo/docker-compose.yml up -d` — real Redis
   primary/replica; verify with `redis-cli info replication`.
2. `make kind-up` / `kubectl apply -k apps/overlays/{aws,gcp}` — local
   two-cluster GitOps topology.
3. `kubectl apply --dry-run=server -f apps/base/` — server-side schema
   validation of every manifest.
4. `terraform apply` in `terraform/aws` and `terraform/gcp` (real accounts,
   after filling in `terraform.tfvars` from the `.example` files).

## Policy reference

| Policy | What it enforces |
|---|---|
| `policy/labels.rego` | `app.kubernetes.io/name`, `app.kubernetes.io/part-of`, `environment`, `team` on every workload resource |
| `policy/pdb.rego` | Deployments with >1 replica need a matching PodDisruptionBudget; PDBs must set `minAvailable` or `maxUnavailable` |
| `policy/networkpolicy.rego` | Deployments must be selected by a NetworkPolicy with both Ingress and Egress policyTypes |
| `policy/security.rego` | `runAsNonRoot` (or non-zero `runAsUser`), no privileged containers, no privilege escalation, read-only root filesystem. Windows pods are excluded — Windows containers run as `ContainerAdministrator` by design |

## License

MIT — see [LICENSE](LICENSE).
