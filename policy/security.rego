# Package: blueprint.security
#
# Enforces non-root container execution and related hardening for every
# container (including init containers) in every workload:
#   - runAsNonRoot must be true, or runAsUser must be a non-zero UID
#   - containers must not run privileged
#   - privilege escalation must be disabled
#   - readOnlyRootFilesystem is required (deny if explicitly false)
#
# Input: a list of Kubernetes resources.
package blueprint.security

import rego.v1

# All pod specs found in workload resources (Deployment/StatefulSet/DaemonSet/
# Job/CronJob and bare Pods). Windows pods are excluded: Windows containers
# run as ContainerAdministrator by design, so Linux non-root enforcement
# does not apply to them (see docs/architecture.md).
pod_specs contains spec if {
	some resource in input
	resource.kind == "Deployment"
	spec := resource.spec.template.spec
	not windows_pod(spec)
}

pod_specs contains spec if {
	some resource in input
	resource.kind == "StatefulSet"
	spec := resource.spec.template.spec
	not windows_pod(spec)
}

pod_specs contains spec if {
	some resource in input
	resource.kind == "DaemonSet"
	spec := resource.spec.template.spec
	not windows_pod(spec)
}

pod_specs contains spec if {
	some resource in input
	resource.kind == "Job"
	spec := resource.spec.template.spec
	not windows_pod(spec)
}

pod_specs contains spec if {
	some resource in input
	resource.kind == "CronJob"
	spec := resource.spec.jobTemplate.spec.template.spec
	not windows_pod(spec)
}

pod_specs contains spec if {
	some resource in input
	resource.kind == "Pod"
	spec := resource.spec
	not windows_pod(spec)
}

windows_pod(spec) if {
	object.get(spec, "nodeSelector", {})["kubernetes.io/os"] == "windows"
}

all_containers contains container if {
	some spec in pod_specs
	some container in object.get(spec, "containers", [])
}

all_containers contains container if {
	some spec in pod_specs
	some container in object.get(spec, "initContainers", [])
}

deny contains msg if {
	some container in all_containers
	not runs_as_non_root(container)
	msg := sprintf(
		"container %q must set securityContext.runAsNonRoot=true (or runAsUser > 0)",
		[object.get(container, "name", "<unnamed>")],
	)
}

runs_as_non_root(container) if {
	ctx := object.get(container, "securityContext", {})
	ctx.runAsNonRoot == true
}

runs_as_non_root(container) if {
	ctx := object.get(container, "securityContext", {})
	is_number(ctx.runAsUser)
	ctx.runAsUser > 0
}

deny contains msg if {
	some container in all_containers
	ctx := object.get(container, "securityContext", {})
	ctx.privileged == true
	msg := sprintf(
		"container %q must not run privileged",
		[object.get(container, "name", "<unnamed>")],
	)
}

deny contains msg if {
	some container in all_containers
	ctx := object.get(container, "securityContext", {})
	ctx.allowPrivilegeEscalation == true
	msg := sprintf(
		"container %q must set allowPrivilegeEscalation=false",
		[object.get(container, "name", "<unnamed>")],
	)
}

deny contains msg if {
	some container in all_containers
	ctx := object.get(container, "securityContext", {})
	ctx.readOnlyRootFilesystem == false
	msg := sprintf(
		"container %q must set readOnlyRootFilesystem=true",
		[object.get(container, "name", "<unnamed>")],
	)
}
