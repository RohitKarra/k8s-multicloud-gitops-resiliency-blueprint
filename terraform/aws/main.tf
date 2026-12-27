terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  # Remote state is recommended for real deployments. Example (fill in your
  # own bucket/table — do NOT commit real values):
  # backend "s3" {
  #   bucket         = "example-terraform-state"
  #   key            = "multicloud/eks/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "example-terraform-locks"
  #   encrypt        = true
  # }
}

# Credentials come from the environment (AWS_PROFILE, AWS_ACCESS_KEY_ID /
# AWS_SECRET_ACCESS_KEY, or an assumed role) — never from tfvars or code.
provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      "app.kubernetes.io/part-of" = "k8s-multicloud-gitops-resiliency-blueprint"
      environment                 = var.environment
      managed-by                  = "terraform"
    }
  }
}

module "vpc" {
  source = "../modules/vpc"

  name               = var.name_prefix
  environment        = var.environment
  cluster_name       = var.cluster_name
  cidr_block         = var.vpc_cidr_block
  availability_zones = var.availability_zones
  public_subnets     = var.public_subnets
  private_subnets    = var.private_subnets
  enable_nat_gateway = var.enable_nat_gateway
}

module "eks" {
  source = "../modules/eks"

  cluster_name              = var.cluster_name
  environment               = var.environment
  kubernetes_version        = var.kubernetes_version
  subnet_ids                = module.vpc.private_subnet_ids
  endpoint_public_access    = var.endpoint_public_access
  linux_desired_size        = var.linux_desired_size
  linux_min_size            = var.linux_min_size
  linux_max_size            = var.linux_max_size
  enable_windows_node_group = var.enable_windows_node_group
  windows_desired_size      = var.windows_desired_size
  windows_min_size          = var.windows_min_size
  windows_max_size          = var.windows_max_size
}
