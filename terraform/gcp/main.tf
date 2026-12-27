terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }

  # Remote state is recommended for real deployments. Example (fill in your
  # own bucket — do NOT commit real values):
  # backend "gcs" {
  #   bucket = "example-terraform-state"
  #   prefix = "multicloud/gke"
  # }
}

# Credentials come from the environment (GOOGLE_APPLICATION_CREDENTIALS or
# `gcloud auth application-default login`) — never from tfvars or code.
provider "google" {
  project = var.project_id
  region  = var.region
}

module "gke" {
  source = "../modules/gke"

  project_id          = var.project_id
  region              = var.region
  cluster_name        = var.cluster_name
  environment         = var.environment
  network_name        = var.network_name
  subnet_cidr         = var.subnet_cidr
  pods_cidr           = var.pods_cidr
  services_cidr       = var.services_cidr
  release_channel     = var.release_channel
  private_nodes       = var.private_nodes
  linux_node_count    = var.linux_node_count
  linux_min_nodes     = var.linux_min_nodes
  linux_max_nodes     = var.linux_max_nodes
  enable_windows_pool = var.enable_windows_pool
  windows_node_count  = var.windows_node_count
  windows_min_nodes   = var.windows_min_nodes
  windows_max_nodes   = var.windows_max_nodes
}
