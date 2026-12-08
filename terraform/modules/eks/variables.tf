variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
}

variable "environment" {
  description = "Environment label (e.g. dev, staging, prod)."
  type        = string
  default     = "prod"
}

variable "kubernetes_version" {
  description = "Kubernetes version for the EKS control plane."
  type        = string
  default     = "1.31"
}

variable "subnet_ids" {
  description = "Private subnet IDs for the cluster and node groups (from the vpc module)."
  type        = list(string)
}

variable "cluster_security_group_ids" {
  description = "Additional security groups attached to the cluster control plane."
  type        = list(string)
  default     = []
}

variable "endpoint_public_access" {
  description = "Allow public access to the cluster API endpoint."
  type        = bool
  default     = true
}

variable "enabled_cluster_log_types" {
  description = "Control plane log types to ship to CloudWatch."
  type        = list(string)
  default     = ["api", "audit", "authenticator"]
}

variable "linux_ami_type" {
  description = "AMI type for Linux nodes."
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "linux_instance_types" {
  description = "Instance types for Linux nodes."
  type        = list(string)
  default     = ["m6i.large"]
}

variable "linux_capacity_type" {
  description = "Capacity type for Linux nodes (ON_DEMAND or SPOT)."
  type        = string
  default     = "ON_DEMAND"
}

variable "linux_disk_size_gb" {
  description = "Disk size (GB) for Linux nodes."
  type        = number
  default     = 50
}

variable "linux_desired_size" {
  description = "Desired Linux node count."
  type        = number
  default     = 2
}

variable "linux_min_size" {
  description = "Minimum Linux node count."
  type        = number
  default     = 2
}

variable "linux_max_size" {
  description = "Maximum Linux node count."
  type        = number
  default     = 6
}

variable "enable_windows_node_group" {
  description = "Create the Windows Server node group for .NET workloads."
  type        = bool
  default     = true
}

variable "windows_ami_type" {
  description = "AMI type for Windows nodes."
  type        = string
  default     = "WINDOWS_CORE_2022_x86_64"
}

variable "windows_instance_types" {
  description = "Instance types for Windows nodes."
  type        = list(string)
  default     = ["m6i.large"]
}

variable "windows_capacity_type" {
  description = "Capacity type for Windows nodes (ON_DEMAND or SPOT)."
  type        = string
  default     = "ON_DEMAND"
}

variable "windows_disk_size_gb" {
  description = "Disk size (GB) for Windows nodes."
  type        = number
  default     = 50
}

variable "windows_desired_size" {
  description = "Desired Windows node count."
  type        = number
  default     = 1
}

variable "windows_min_size" {
  description = "Minimum Windows node count."
  type        = number
  default     = 1
}

variable "windows_max_size" {
  description = "Maximum Windows node count."
  type        = number
  default     = 3
}

variable "vpc_cni_addon_version" {
  description = "Version of the vpc-cni EKS add-on (null = provider default)."
  type        = string
  default     = null
}

variable "coredns_addon_version" {
  description = "Version of the coredns EKS add-on (null = provider default)."
  type        = string
  default     = null
}

variable "kube_proxy_addon_version" {
  description = "Version of the kube-proxy EKS add-on (null = provider default)."
  type        = string
  default     = null
}

variable "tags" {
  description = "Additional tags merged into every resource."
  type        = map(string)
  default     = {}
}
