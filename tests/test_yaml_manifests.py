"""Integration tests: every YAML manifest in the repo must parse, and every
workload resource must carry the mandatory labels the OPA policies enforce.
Also validates the Flux Kustomization wiring (paths exist, sourceRefs match).
"""

import unittest
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parent.parent

REQUIRED_LABELS = {
    "app.kubernetes.io/name",
    "app.kubernetes.io/part-of",
    "environment",
    "team",
}

# Kinds the labels policy applies to.
LABELED_KINDS = {
    "Deployment",
    "StatefulSet",
    "DaemonSet",
    "Service",
    "ConfigMap",
    "PodDisruptionBudget",
    "NetworkPolicy",
    "HorizontalPodAutoscaler",
    "Job",
    "CronJob",
}

# Flux CRDs and other non-workload kinds are skipped for label checks.
SKIP_LABEL_KINDS = {
    "GitRepository",
    "Kustomization",
    "HelmRelease",
    "HelmRepository",
    "Namespace",
}


def iter_yaml_files():
    """Kubernetes manifests only — excludes CI workflow and Compose files,
    which are YAML but not K8s resources (tested separately below)."""
    for path in sorted(REPO_ROOT.rglob("*.yaml")):
        if ".terraform" in path.parts or "reports" in path.parts:
            continue
        if ".github" in path.parts or path.name == "docker-compose.yml":
            continue
        yield path
    for path in sorted(REPO_ROOT.rglob("*.yml")):
        if ".terraform" in path.parts or "reports" in path.parts:
            continue
        if ".github" in path.parts or path.name == "docker-compose.yml":
            continue
        yield path


def load_all_docs(path):
    with open(path, encoding="utf-8") as fh:
        return [doc for doc in yaml.safe_load_all(fh) if doc is not None]


class TestYamlManifests(unittest.TestCase):
    def test_all_yaml_files_parse(self):
        files = list(iter_yaml_files())
        self.assertGreater(len(files), 10, "expected many YAML manifests")
        for path in files:
            with self.subTest(path=str(path.relative_to(REPO_ROOT))):
                docs = load_all_docs(path)
                self.assertGreater(len(docs), 0, f"{path} has no documents")
                for doc in docs:
                    self.assertIsInstance(doc, dict)
                    self.assertIn("apiVersion", doc)
                    self.assertIn("kind", doc)

    def test_workload_resources_carry_required_labels(self):
        for path in iter_yaml_files():
            for doc in load_all_docs(path):
                if doc.get("kind") not in LABELED_KINDS:
                    continue
                with self.subTest(
                    path=str(path.relative_to(REPO_ROOT)),
                    kind=doc["kind"],
                    name=doc.get("metadata", {}).get("name"),
                ):
                    labels = doc.get("metadata", {}).get("labels", {})
                    missing = REQUIRED_LABELS - set(labels)
                    self.assertEqual(
                        missing, set(), f"missing labels: {sorted(missing)}"
                    )

    def test_deployments_have_matching_pdb(self):
        """Mirror of policy/pdb.rego at the manifest level."""
        resources = []
        for path in iter_yaml_files():
            resources.extend(load_all_docs(path))
        for dep in [r for r in resources if r.get("kind") == "Deployment"]:
            replicas = dep.get("spec", {}).get("replicas", 1)
            if replicas <= 1:
                continue
            dep_labels = dep["spec"]["template"]["metadata"]["labels"]
            dep_ns = dep.get("metadata", {}).get("namespace", "default")
            covered = any(
                r.get("kind") == "PodDisruptionBudget"
                and r.get("metadata", {}).get("namespace", "default") == dep_ns
                and r.get("spec", {}).get("selector", {}).get("matchLabels")
                and all(
                    dep_labels.get(k) == v
                    for k, v in r["spec"]["selector"]["matchLabels"].items()
                )
                for r in resources
            )
            self.assertTrue(
                covered,
                f"Deployment {dep_ns}/{dep['metadata']['name']} has no PDB",
            )

    def test_flux_kustomizations_reference_existing_paths(self):
        for cluster in ("aws", "gcp"):
            apps = REPO_ROOT / "clusters" / cluster / "apps.yaml"
            docs = load_all_docs(apps)
            kust = [d for d in docs if d.get("kind") == "Kustomization"][0]
            rel_path = kust["spec"]["path"].lstrip("./")
            self.assertTrue(
                (REPO_ROOT / rel_path).is_dir(),
                f"clusters/{cluster}/apps.yaml points at missing path {rel_path}",
            )
            self.assertEqual(kust["spec"]["sourceRef"]["name"], "flux-system")


class TestNonK8sYaml(unittest.TestCase):
    def test_ci_workflow_parses(self):
        docs = load_all_docs(REPO_ROOT / ".github" / "workflows" / "ci.yml")
        self.assertEqual(docs[0]["name"], "CI")
        self.assertIn("terraform", docs[0]["jobs"])
        self.assertIn("opa", docs[0]["jobs"])
        self.assertIn("python", docs[0]["jobs"])

    def test_docker_compose_parses(self):
        docs = load_all_docs(REPO_ROOT / "redis-geo" / "docker-compose.yml")
        services = docs[0]["services"]
        self.assertIn("redis-primary", services)
        self.assertIn("redis-replica", services)
        self.assertIn("simulator", services)


class TestKindConfig(unittest.TestCase):
    def test_kind_config_parses(self):
        docs = load_all_docs(REPO_ROOT / "kind" / "kind-config.yaml")
        self.assertEqual(docs[0]["kind"], "Cluster")
        self.assertGreaterEqual(len(docs[0]["nodes"]), 2)


if __name__ == "__main__":
    unittest.main()
