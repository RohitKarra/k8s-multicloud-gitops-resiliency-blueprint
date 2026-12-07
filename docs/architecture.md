# Architecture

## Topology

Two active Kubernetes clusters, one per cloud, kept in sync from a single
Git repository by Flux CD:

- **AWS EKS** (`us-east-1`) — primary region. Mixed Linux (JVM / Node.js)
  and Windows (.NET) managed node groups.
- **GCP GKE** (`us-central1`) — warm standby region. VPC-native cluster
  with Linux and Windows node pools.

Traffic enters through a global Layer-7 load balancer. Health checks run
every 5s; after 3 consecutive failures the failover controller promotes
the GCP Redis replica, shifts 100% of traffic, and the old primary rejoins
as a replica when it recovers (see `redis-geo/k8s/failover-config.yaml`).

## Why not DNS failover?

DNS-based failover inherits resolver TTL caching (typically 30–300s) and
client-side caching on top of it. This design shifts traffic at the load
balancer instead, so the failover time is bounded by detection +
promotion + weight shift — measured in the simulation at p99 ≈ 608 ms —
rather than by TTL expiry.

## Geo-replicated Redis

Writes go to the AWS primary and replicate asynchronously to GCP with a
configurable lag (default 25 ms, ±50% jitter in the simulator). On
failover, in-flight replication is replayed from the primary's write-ahead
log before promotion completes, so no acknowledged write is lost. The
simulation in `redis-geo/simulator/` models exactly this pipeline; see
`docs/sample-failover-report.md` for a 20-trial run.

## Policy gates (OPA)

Four Rego packages in `policy/` run in CI before any Terraform apply or
Flux sync:

| Package | Rule |
|---|---|
| `blueprint.labels` | Every workload resource carries `app.kubernetes.io/name`, `app.kubernetes.io/part-of`, `environment`, `team` |
| `blueprint.pdb` | Deployments with >1 replica need a matching PodDisruptionBudget in the same namespace |
| `blueprint.networkpolicy` | Deployments must be selected by a NetworkPolicy declaring both Ingress and Egress |
| `blueprint.security` | Non-root containers, no privileged, no privilege escalation, read-only root filesystem |

### Windows exception

The non-root rule is Linux-scoped. Windows containers run as
`ContainerAdministrator` by design, so `pod_specs` in `security.rego`
excludes pods with `nodeSelector: kubernetes.io/os: windows`. Windows
workloads still go through the labels, PDB, and NetworkPolicy gates.

## Availability math

Availability is modelled over a 30-day window with one failover:

```
availability = 1 - failover_seconds / 2,592,000
```

A 608 ms failover (p99) yields 0.99999976 — comfortably above the 99.99%
target, which alone permits ~4m19s of downtime per month. The binding
constraint is therefore the sub-second failover, not the availability
budget.

## Terraform layout

```
terraform/
  modules/
    vpc/   AWS VPC, subnets, NAT (consumed by EKS)
    eks/   EKS cluster, Linux + Windows node groups, IRSA OIDC, add-ons
    gke/   VPC-native GKE cluster, Linux + Windows pools, Workload Identity
  aws/     root module wiring vpc + eks
  gcp/     root module wiring gke
```

No credentials, account IDs, or project IDs are hardcoded anywhere:
providers authenticate from the environment (`AWS_PROFILE` /
`AWS_ACCESS_KEY_ID`, `GOOGLE_APPLICATION_CREDENTIALS`), and project/region
values come from `terraform.tfvars` (gitignored; see `*.tfvars.example`).
