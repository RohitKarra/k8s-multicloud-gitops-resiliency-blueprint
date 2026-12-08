variable "project_id" {
  description = "GCP project ID. Set via tfvars or TF_VAR_project_id — never hardcode."
  type        = string
}

variable "region" {
  description = "GCP region for the cluster (e.g. us-central1)."
  type        = string
  default     = "us-central1"
}

variable "cluster_name" {
  description = "Name of the GKE cluster."
  type        = string
  default     = "multicloud-gke"
}

variable "environment" {
  description = "Environment label."
  type        = string
  default     = "prod"
}

variable "network_name" {
  description = "Name of the VPC network to create."
  type        = string
  default     = "multicloud-gke-vpc"
}

variable "subnet_cidr" {
  description = "Primary CIDR for the cluster subnetwork."
  type        = string
  default     = "10.10.0.0/20"
}

variable "pods_cidr" {
  description = "CIDR for the pod secondary range."
  type        = string
  default     = "10.20.0.0/16"
}

variable "services_cidr" {
  description = "CIDR for the service secondary range."
  type        = string
  default     = "10.30.0.0/20"
}

variable "release_channel" {
  description = "GKE release channel (RAPID, REGULAR, STABLE)."
  type        = string
  default     = "REGULAR"
}

variable "private_nodes" {
  description = "Use private nodes (no public IPs on worker nodes)."
  type        = bool
  default     = true
}

variable "linux_node_count" {
  description = "Initial Linux node count."
  type        = number
  default     = 2
}

variable "linux_min_nodes" {
  description = "Minimum Linux nodes."
  type        = number
  default     = 2
}

variable "linux_max_nodes" {
  description = "Maximum Linux nodes."
  type        = number
  default     = 6
}

variable "enable_windows_pool" {
  description = "Create the Windows Server node pool."
  type        = bool
  default     = true
}

variable "windows_node_count" {
  description = "Initial Windows node count."
  type        = number
  default     = 1
}

variable "windows_min_nodes" {
  description = "Minimum Windows nodes."
  type        = number
  default     = 1
}

variable "windows_max_nodes" {
  description = "Maximum Windows nodes."
  type        = number
  default     = 3
}
