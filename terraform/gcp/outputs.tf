output "cluster_name" {
  description = "Name of the GKE cluster."
  value       = module.gke.cluster_name
}

output "cluster_endpoint" {
  description = "Endpoint of the GKE control plane."
  value       = module.gke.cluster_endpoint
  sensitive   = true
}

output "network_name" {
  description = "Name of the VPC network."
  value       = module.gke.network_name
}

output "subnetwork_name" {
  description = "Name of the cluster subnetwork."
  value       = module.gke.subnetwork_name
}

output "configure_kubectl" {
  description = "Command to configure kubectl for this cluster."
  value       = "gcloud container clusters get-credentials ${module.gke.cluster_name} --region ${var.region} --project ${var.project_id}"
}
