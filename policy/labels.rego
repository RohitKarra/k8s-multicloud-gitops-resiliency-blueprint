# Package: blueprint.labels
#
# Enforces mandatory labels on every namespaced workload resource so that
# cost attribution, ownership, and GitOps reconciliation are always possible.
#
# Input: a list of Kubernetes resources (e.g. all manifests in a Kustomize
# build, or a single-element list). Each resource is checked independently.
package blueprint.labels

import rego.v1

# Labels every workload-bearing resource must carry.
required_labels := {
	"app.kubernetes.io/name",
	"app.kubernetes.io/part-of",
	"environment",
	"team",
}

# Resource kinds this policy applies to. Cluster-scoped kinds that do not
# carry workload labels (e.g. Namespace itself) are excluded.
labeled_kinds := {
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

deny contains msg if {
	some resource in input
	resource.kind in labeled_kinds
	labels := object.get(resource.metadata, "labels", {})
	missing := {label | some label in required_labels; not labels[label]}
	count(missing) > 0
	msg := sprintf(
		"%s %s/%s is missing required label(s): %v",
		[
			resource.kind,
			object.get(resource.metadata, "namespace", "default"),
			object.get(resource.metadata, "name", "<unnamed>"),
			sort(missing),
		],
	)
}
