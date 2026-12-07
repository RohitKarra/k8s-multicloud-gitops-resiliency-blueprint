package blueprint.pdb_test

import rego.v1

import data.blueprint.pdb

deployment_ha := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {
		"replicas": 3,
		"template": {"metadata": {"labels": {"app": "demo-app"}}},
	},
}

deployment_single := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {
		"replicas": 1,
		"template": {"metadata": {"labels": {"app": "demo-app"}}},
	},
}

matching_pdb := {
	"apiVersion": "policy/v1",
	"kind": "PodDisruptionBudget",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {
		"minAvailable": 1,
		"selector": {"matchLabels": {"app": "demo-app"}},
	},
}

pdb_wrong_namespace := {
	"apiVersion": "policy/v1",
	"kind": "PodDisruptionBudget",
	"metadata": {"name": "demo-app", "namespace": "other"},
	"spec": {
		"minAvailable": 1,
		"selector": {"matchLabels": {"app": "demo-app"}},
	},
}

pdb_no_budget := {
	"apiVersion": "policy/v1",
	"kind": "PodDisruptionBudget",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {"selector": {"matchLabels": {"app": "demo-app"}}},
}

test_ha_deployment_with_matching_pdb_allowed if {
	count(pdb.deny) == 0 with input as [deployment_ha, matching_pdb]
}

test_ha_deployment_without_pdb_denied if {
	count(pdb.deny) == 1 with input as [deployment_ha]
}

test_single_replica_needs_no_pdb if {
	count(pdb.deny) == 0 with input as [deployment_single]
}

test_pdb_in_wrong_namespace_does_not_cover if {
	count(pdb.deny) == 1 with input as [deployment_ha, pdb_wrong_namespace]
}

test_pdb_without_budget_denied if {
	# The PDB itself is invalid (no minAvailable/maxUnavailable).
	count(pdb.deny) == 1 with input as [deployment_single, pdb_no_budget]
}
