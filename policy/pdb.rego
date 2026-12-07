# Package: blueprint.pdb
#
# Enforces PodDisruptionBudgets: any Deployment running more than one replica
# must be covered by a PodDisruptionBudget whose selector matches the
# Deployment's pod template labels, in the same namespace. This is what keeps
# voluntary disruptions (node drains, upgrades) from taking a service to zero.
#
# Input: a list of Kubernetes resources.
package blueprint.pdb

import rego.v1

deny contains msg if {
	some dep in input
	dep.kind == "Deployment"
	replicas := object.get(dep.spec, "replicas", 1)
	replicas > 1
	not pdb_covers(dep)
	msg := sprintf(
		"Deployment %s/%s runs %d replicas with no matching PodDisruptionBudget",
		[
			object.get(dep.metadata, "namespace", "default"),
			object.get(dep.metadata, "name", "<unnamed>"),
			replicas,
		],
	)
}

# True when a PDB exists in the same namespace whose selector is a subset of
# the Deployment's pod template labels.
pdb_covers(dep) if {
	some pdb in input
	pdb.kind == "PodDisruptionBudget"
	object.get(pdb.metadata, "namespace", "default") == object.get(dep.metadata, "namespace", "default")
	selector := object.get(object.get(pdb.spec, "selector", {}), "matchLabels", {})
	count(selector) > 0
	every label, value in selector {
		object.get(dep.spec.template.metadata, "labels", {})[label] == value
	}
}

# A PDB must actually allow at least one pod to stay up.
deny contains msg if {
	some pdb in input
	pdb.kind == "PodDisruptionBudget"
	min_available := object.get(pdb.spec, "minAvailable", null)
	max_unavailable := object.get(pdb.spec, "maxUnavailable", null)
	min_available == null
	max_unavailable == null
	msg := sprintf(
		"PodDisruptionBudget %s/%s sets neither minAvailable nor maxUnavailable",
		[
			object.get(pdb.metadata, "namespace", "default"),
			object.get(pdb.metadata, "name", "<unnamed>"),
		],
	)
}
