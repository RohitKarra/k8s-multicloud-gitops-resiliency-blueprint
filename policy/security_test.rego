package blueprint.security_test

import rego.v1

import data.blueprint.security

hardened_container := {
	"name": "app",
	"image": "nginx:1.27",
	"securityContext": {
		"runAsNonRoot": true,
		"runAsUser": 10001,
		"allowPrivilegeEscalation": false,
		"readOnlyRootFilesystem": true,
		"capabilities": {"drop": ["ALL"]},
	},
}

root_container := {
	"name": "app",
	"image": "nginx:1.27",
	"securityContext": {"runAsUser": 0},
}

privileged_container := {
	"name": "app",
	"image": "nginx:1.27",
	"securityContext": {
		"runAsNonRoot": true,
		"privileged": true,
		"allowPrivilegeEscalation": false,
		"readOnlyRootFilesystem": true,
	},
}

escalating_container := {
	"name": "app",
	"image": "nginx:1.27",
	"securityContext": {
		"runAsNonRoot": true,
		"allowPrivilegeEscalation": true,
		"readOnlyRootFilesystem": true,
	},
}

writable_fs_container := {
	"name": "app",
	"image": "nginx:1.27",
	"securityContext": {
		"runAsNonRoot": true,
		"allowPrivilegeEscalation": false,
		"readOnlyRootFilesystem": false,
	},
}

no_context_container := {
	"name": "app",
	"image": "nginx:1.27",
}

deployment_with(container) := deployment if {
	deployment := {
		"apiVersion": "apps/v1",
		"kind": "Deployment",
		"metadata": {"name": "demo-app", "namespace": "demo"},
		"spec": {
			"replicas": 2,
			"template": {"spec": {"containers": [container]}},
		},
	}
}

test_hardened_container_allowed if {
	count(security.deny) == 0 with input as [deployment_with(hardened_container)]
}

test_root_container_denied if {
	count(security.deny) == 1 with input as [deployment_with(root_container)]
}

test_privileged_container_denied if {
	count(security.deny) == 1 with input as [deployment_with(privileged_container)]
}

test_escalating_container_denied if {
	count(security.deny) == 1 with input as [deployment_with(escalating_container)]
}

test_writable_rootfs_denied if {
	count(security.deny) == 1 with input as [deployment_with(writable_fs_container)]
}

test_missing_security_context_denied if {
	count(security.deny) == 1 with input as [deployment_with(no_context_container)]
}

test_init_container_checked_too if {
	deployment := {
		"apiVersion": "apps/v1",
		"kind": "Deployment",
		"metadata": {"name": "demo-app", "namespace": "demo"},
		"spec": {
			"replicas": 2,
			"template": {"spec": {
				"containers": [hardened_container],
				"initContainers": [root_container],
			}},
		},
	}
	count(security.deny) == 1 with input as [deployment]
}
