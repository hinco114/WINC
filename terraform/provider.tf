terraform {
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.1"
    }
  }
}

locals {
  aws_region = "ap-northeast-2"
}

provider "aws" {
  region = local.aws_region

  default_tags {
    tags = var.common_tags
  }
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}

provider "helm" {
  alias = "eks"

  kubernetes = {
    host                   = module.eks-cluster.endpoint
    cluster_ca_certificate = base64decode(module.eks-cluster.certificate_authority_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--region", local.aws_region, "--cluster-name", module.eks-cluster.name]
    }
  }
}
