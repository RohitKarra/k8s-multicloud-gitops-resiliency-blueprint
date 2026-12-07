terraform {
  required_version = ">= 1.5.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

# ---------------------------------------------------------------------------
# GKE module — VPC-native GKE cluster with separate Linux and Windows node
# pools, Workload Identity, and secondary IP ranges for pods/services.
# All values are variables; no credentials, project IDs, or account IDs
# are hardcoded.
# ---------------------------------------------------------------------------

locals {
  labels = merge(
    {
      "app.kubernetes.io/part-of" = "k8s-multicloud-gitops-resiliency-blueprint"
      "environment"               = var.environment
      "managed-by"                = "terraform"
    },
    var.labels,
  )
}

resource "google_compute_network" "this" {
  name                    = var.network_name
  project                 = var.project_id
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

resource "google_compute_subnetwork" "this" {
  name          = "${var.network_name}-subnet"
  project       = var.project_id
  region        = var.region
  network       = google_compute_network.this.id
  ip_cidr_range = var.subnet_cidr

  secondary_ip_range {
    range_name    = var.pods_range_name
    ip_cidr_range = var.pods_cidr
  }

  secondary_ip_range {
    range_name    = var.services_range_name
    ip_cidr_range = var.services_cidr
  }
}

resource "google_service_account" "gke_nodes" {
  account_id   = "${var.cluster_name}-nodes"
  display_name = "GKE node service account for ${var.cluster_name}"
  project      = var.project_id
}

resource "google_container_cluster" "this" {
  name     = var.cluster_name
  location = var.region
  project  = var.project_id

  network    = google_compute_network.this.id
  subnetwork = google_compute_subnetwork.this.id

  release_channel {
    channel = var.release_channel
  }

  # VPC-native (alias IP) networking — required for the geo-replication design.
  ip_allocation_policy {
    cluster_secondary_range_name  = var.pods_range_name
    services_secondary_range_name = var.services_range_name
  }

  # Remove the default node pool; pools are declared explicitly below.
  remove_default_node_pool = true
  initial_node_count       = 1

  deletion_protection = var.deletion_protection

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  network_policy {
    enabled = true
  }

  private_cluster_config {
    enable_private_nodes    = var.private_nodes
    enable_private_endpoint = false
    master_ipv4_cidr_block  = var.master_cidr_block
  }

  resource_labels = local.labels

  maintenance_policy {
    daily_maintenance_window {
      start_time = var.maintenance_window_start
    }
  }

  depends_on = [google_compute_subnetwork.this]
}

# Linux node pool — general-purpose workloads.
resource "google_container_node_pool" "linux" {
  name       = "${var.cluster_name}-linux"
  location   = var.region
  cluster    = google_container_cluster.this.name
  project    = var.project_id
  node_count = var.linux_node_count

  autoscaling {
    min_node_count = var.linux_min_nodes
    max_node_count = var.linux_max_nodes
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type    = var.linux_machine_type
    image_type      = "COS_CONTAINERD"
    disk_size_gb    = var.linux_disk_size_gb
    service_account = google_service_account.gke_nodes.email

    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform",
    ]

    labels = merge(local.labels, { "node-pool" = "linux" })

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }
  }
}

# Windows node pool — .NET / Windows Server workloads (LTSC 2022).
resource "google_container_node_pool" "windows" {
  count      = var.enable_windows_pool ? 1 : 0
  name       = "${var.cluster_name}-windows"
  location   = var.region
  cluster    = google_container_cluster.this.name
  project    = var.project_id
  node_count = var.windows_node_count

  autoscaling {
    min_node_count = var.windows_min_nodes
    max_node_count = var.windows_max_nodes
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type    = var.windows_machine_type
    image_type      = "WINDOWS_LTSC2022"
    disk_size_gb    = var.windows_disk_size_gb
    service_account = google_service_account.gke_nodes.email

    oauth_scopes = [
      "https://www.googleapis.com/auth/cloud-platform",
    ]

    labels = merge(local.labels, { "node-pool" = "windows" })

    taint {
      key    = "os"
      value  = "windows"
      effect = "NO_SCHEDULE"
    }
  }
}
