variable "aws_region" {
  description = "AWS region for the EKS cluster (e.g. us-east-1)."
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
  description = "Name prefix for VPC and related resources."
  type        = string
  default     = "multicloud-demo"
}

variable "environment" {
  description = "Environment label."
  type        = string
  default     = "prod"
}

variable "cluster_name" {
  description = "Name of the EKS cluster."
  type        = string
  default     = "multicloud-eks"
}

variable "kubernetes_version" {
  description = "Kubernetes version for the EKS control plane."
  type        = string
  default     = "1.31"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones for subnets."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

variable "public_subnets" {
  description = "CIDR blocks for public subnets."
  type        = list(string)
  default     = ["10.0.0.0/20", "10.0.16.0/20", "10.0.32.0/20"]
}

variable "private_subnets" {
  description = "CIDR blocks for private subnets."
  type        = list(string)
  default     = ["10.0.48.0/20", "10.0.64.0/20", "10.0.80.0/20"]
}

variable "enable_nat_gateway" {
  description = "Create a NAT gateway for private subnet egress."
  type        = bool
  default     = true
}

variable "endpoint_public_access" {
  description = "Allow public access to the cluster API endpoint."
  type        = bool
  default     = true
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
  description = "Create the Windows Server node group."
  type        = bool
  default     = true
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
