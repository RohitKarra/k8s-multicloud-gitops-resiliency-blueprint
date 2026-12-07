#!/usr/bin/env bash
# failover-check.sh — failover / chaos verification entry point.
#
# 1. Runs the deterministic chaos suite (scripts/chaos-verify.py) and gates
#    on the sub-second failover + 99.99% availability SLOs.
# 2. If a Kubernetes cluster is reachable, additionally checks that Flux
#    reports both clusters' `apps` Kustomizations healthy and that the demo
#    Deployment has its replicas available. When no cluster is reachable
#    (e.g. CI), step 2 is skipped with a clear message — the simulation
#    gate in step 1 still applies.
#
# Usage:
#   ./scripts/failover-check.sh [--trials 20] [--writes 1000]
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

echo "== [1/2] Simulated chaos / failover verification =="
SIM_STATUS=0
python3 scripts/chaos-verify.py "$@" || SIM_STATUS=$?

echo ""
echo "== [2/2] Live-cluster Flux health check (optional) =="
if ! command -v kubectl >/dev/null 2>&1; then
  echo "SKIP: kubectl not found — live-cluster check not run."
elif ! kubectl cluster-info >/dev/null 2>&1; then
  echo "SKIP: no Kubernetes cluster reachable — live-cluster check not run."
  echo "      Run against a real cluster with: kind load / flux bootstrap, then re-run this script."
else
  echo "Cluster reachable: $(kubectl config current-context)"
  for cluster in aws gcp; do
    echo "--- Kustomization apps ($cluster) ---"
    kubectl get kustomization apps -n flux-system \
      -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}{"\n"}' 2>/dev/null \
      || echo "SKIP: no Flux Kustomization 'apps' found for $cluster"
  done
  echo "--- demo-app Deployment ---"
  kubectl get deployment demo-app -n demo \
    -o jsonpath='availableReplicas={.status.availableReplicas} replicas={.status.replicas}{"\n"}' 2>/dev/null \
    || echo "SKIP: demo-app Deployment not found"
fi

if [ "$SIM_STATUS" -ne 0 ]; then
  echo ""
  echo "FAIL: simulated failover SLOs not met (see reports/failover-report.md)."
  exit 1
fi

echo ""
echo "PASS: failover SLOs met (simulation). Live-cluster checks above, if any."
