package blueprint.labels_test

import rego.v1

import data.blueprint.labels

deployment_with_labels := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {
		"name": "demo-app",
		"namespace": "demo",
		"labels": {
			"app.kubernetes.io/name": "demo-app",
			"app.kubernetes.io/part-of": "k8s-multicloud-gitops-resiliency-blueprint",
			"environment": "prod",
			"team": "platform",
		},
	},
	"spec": {"replicas": 2},
}

deployment_missing_label := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {
		"name": "demo-app",
		"namespace": "demo",
		"labels": {
			"app.kubernetes.io/name": "demo-app",
			"app.kubernetes.io/part-of": "k8s-multicloud-gitops-resiliency-blueprint",
			"environment": "prod",
		},
	},
	"spec": {"replicas": 2},
}

deployment_no_labels := {
	"apiVersion": "apps/v1",
	"kind": "Deployment",
	"metadata": {"name": "demo-app", "namespace": "demo"},
	"spec": {"replicas": 2},
}

test_fully_labeled_deployment_allowed if {
	count(labels.deny) == 0 with input as [deployment_with_labels]
}

test_missing_one_label_denied if {
	count(labels.deny) == 1 with input as [deployment_missing_label]
}

test_no_labels_denied if {
	count(labels.deny) == 1 with input as [deployment_no_labels]
}

test_denial_names_missing_label if {
	some msg in labels.deny with input as [deployment_missing_label]
	contains(msg, "team")
}

test_namespace_not_checked if {
	# Namespaces are cluster-scoped and carry different labeling conventions.
	ns := {"apiVersion": "v1", "kind": "Namespace", "metadata": {"name": "demo"}}
	count(labels.deny) == 0 with input as [ns]
}
