package blueprint.networkpolicy_test

import rego.v1

import data.blueprint.networkpolicy

deployment := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {
		"replicas": 2,
		"template": {"metadata": {"labels": {"app": "demo-app"}}},
	},
}

full_policy := {
	"apiVersion": "networking.k8s.io/v1",
	"kind": "NetworkPolicy",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {
		"podSelector": {"matchLabels": {"app": "demo-app"}},
		"policyTypes": ["Ingress", "Egress"],
		"ingress": [{"from": [{"namespaceSelector": {}}]}],
		"egress": [{"to": [{"namespaceSelector": {}}]}],
	},
}

ingress_only_policy := {
	"apiVersion": "networking.k8s.io/v1",
	"kind": "NetworkPolicy",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {
		"podSelector": {"matchLabels": {"app": "demo-app"}},
		"policyTypes": ["Ingress"],
		"ingress": [{"from": [{"namespaceSelector": {}}]}],
	},
}

default_deny_all := {
	"apiVersion": "networking.k8s.io/v1",
	"kind": "NetworkPolicy",
	"metadata": {"name": "default-deny", "namespace": "demo"},
	"spec": {
		"podSelector": {},
		"policyTypes": ["Ingress", "Egress"],
	},
}

test_deployment_with_matching_policy_allowed if {
	count(networkpolicy.deny) == 0 with input as [deployment, full_policy]
}

test_deployment_without_policy_denied if {
	count(networkpolicy.deny) == 1 with input as [deployment]
}

test_empty_selector_policy_covers_all_pods if {
	count(networkpolicy.deny) == 0 with input as [deployment, default_deny_all]
}

test_ingress_only_policy_denied if {
	# The policy covers the deployment but is missing Egress.
	count(networkpolicy.deny) == 1 with input as [deployment, ingress_only_policy]
}
