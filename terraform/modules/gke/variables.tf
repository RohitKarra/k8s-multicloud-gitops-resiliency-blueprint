variable "project_id" {
  description = "GCP project ID. Set via tfvars or the TF_VAR_project_id environment variable — never hardcode."
  type        = string
}

variable "region" {
  description = "GCP region for the cluster (e.g. us-central1)."
  type        = string
}

variable "cluster_name" {
  description = "Name of the GKE cluster."
  type        = string
}

variable "environment" {
  description = "Environment label (e.g. dev, staging, prod)."
  type        = string
  default     = "prod"
}

variable "network_name" {
  description = "Name of the VPC network to create."
  type        = string
}

variable "subnet_cidr" {
  description = "Primary CIDR for the cluster subnetwork."
  type        = string
  default     = "10.10.0.0/20"
}

variable "pods_range_name" {
  description = "Name of the secondary range for pod IPs."
  type        = string
  default     = "gke-pods"
}

variable "pods_cidr" {
  description = "CIDR for the pod secondary range."
  type        = string
  default     = "10.20.0.0/16"
}

variable "services_range_name" {
  description = "Name of the secondary range for service IPs."
  type        = string
  default     = "gke-services"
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

variable "master_cidr_block" {
  description = "CIDR block for the private control plane."
  type        = string
  default     = "172.16.0.0/28"
}

variable "deletion_protection" {
  description = "Prevent accidental cluster deletion."
  type        = bool
  default     = true
}

variable "maintenance_window_start" {
  description = "Daily maintenance window start time (HH:MM, UTC)."
  type        = string
  default     = "03:00"
}

variable "linux_node_count" {
  description = "Initial Linux node count."
  type        = number
  default     = 2
}

variable "linux_min_nodes" {
  description = "Minimum Linux nodes (autoscaling floor)."
  type        = number
  default     = 2
}

variable "linux_max_nodes" {
  description = "Maximum Linux nodes (autoscaling ceiling)."
  type        = number
  default     = 6
}

variable "linux_machine_type" {
  description = "Machine type for Linux nodes."
  type        = string
  default     = "e2-standard-4"
}

variable "linux_disk_size_gb" {
  description = "Boot disk size (GB) for Linux nodes."
  type        = number
  default     = 100
}

variable "enable_windows_pool" {
  description = "Create the Windows Server node pool for .NET workloads."
  type        = bool
  default     = true
}

variable "windows_node_count" {
  description = "Initial Windows node count."
  type        = number
  default     = 1
}

variable "windows_min_nodes" {
  description = "Minimum Windows nodes (autoscaling floor)."
  type        = number
  default     = 1
}

variable "windows_max_nodes" {
  description = "Maximum Windows nodes (autoscaling ceiling)."
  type        = number
  default     = 3
}

variable "windows_machine_type" {
  description = "Machine type for Windows nodes."
  type        = string
  default     = "e2-standard-4"
}

variable "windows_disk_size_gb" {
  description = "Boot disk size (GB) for Windows nodes."
  type        = number
  default     = 100
}

variable "labels" {
  description = "Additional resource labels merged into every resource."
  type        = map(string)
  default     = {}
}
