# Package: blueprint.networkpolicy
#
# Enforces NetworkPolicies: every Deployment must be selected by at least one
# NetworkPolicy in the same namespace (default-deny posture), and every
# NetworkPolicy must declare both ingress and egress policyTypes so that
# traffic is restricted in both directions.
#
# Input: a list of Kubernetes resources.
package blueprint.networkpolicy

import rego.v1

deny contains msg if {
	some dep in input
	dep.kind == "Deployment"
	not network_policy_covers(dep)
	msg := sprintf(
		"Deployment %s/%s is not selected by any NetworkPolicy in its namespace",
		[
			object.get(dep.metadata, "namespace", "default"),
			object.get(dep.metadata, "name", "<unnamed>"),
		],
	)
}

network_policy_covers(dep) if {
	some np in input
	np.kind == "NetworkPolicy"
	object.get(np.metadata, "namespace", "default") == object.get(dep.metadata, "namespace", "default")
	selector := object.get(object.get(np.spec, "podSelector", {}), "matchLabels", {})

	# An empty podSelector selects ALL pods in the namespace.
	count(selector) == 0
}

network_policy_covers(dep) if {
	some np in input
	np.kind == "NetworkPolicy"
	object.get(np.metadata, "namespace", "default") == object.get(dep.metadata, "namespace", "default")
	selector := object.get(object.get(np.spec, "podSelector", {}), "matchLabels", {})
	count(selector) > 0
	every label, value in selector {
		object.get(dep.spec.template.metadata, "labels", {})[label] == value
	}
}

deny contains msg if {
	some np in input
	np.kind == "NetworkPolicy"
	policy_types := object.get(np.spec, "policyTypes", [])
	not contains_both_directions(policy_types)
	msg := sprintf(
		"NetworkPolicy %s/%s must declare both Ingress and Egress policyTypes",
		[
			object.get(np.metadata, "namespace", "default"),
			object.get(np.metadata, "name", "<unnamed>"),
		],
	)
}

contains_both_directions(policy_types) if {
	"Ingress" in policy_types
	"Egress" in policy_types
}
