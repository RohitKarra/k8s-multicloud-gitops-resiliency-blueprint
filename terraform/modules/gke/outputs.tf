output "cluster_name" {
  description = "Name of the GKE cluster."
  value       = google_container_cluster.this.name
}

output "cluster_endpoint" {
  description = "Endpoint of the GKE control plane."
  value       = google_container_cluster.this.endpoint
  sensitive   = true
}

output "cluster_location" {
  description = "Location (region) of the GKE cluster."
  value       = google_container_cluster.this.location
}

output "network_id" {
  description = "Self-link of the VPC network."
  value       = google_compute_network.this.id
}

output "network_name" {
  description = "Name of the VPC network."
  value       = google_compute_network.this.name
}

output "subnetwork_name" {
  description = "Name of the cluster subnetwork."
  value       = google_compute_subnetwork.this.name
}

output "node_service_account" {
  description = "Email of the node service account."
  value       = google_service_account.gke_nodes.email
}
