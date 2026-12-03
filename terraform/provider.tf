terraform {
  required_version = ">= 1.11.0"

  backend "s3" {
    key          = "winc/infra/terraform.tfstate"
    region       = "ap-northeast-2"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.1"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.0"
    }
  }
}

locals {
  aws_region = "ap-northeast-2"

  eks_connection = {
    host                   = module.eks-cluster.endpoint
    cluster_ca_certificate = base64decode(module.eks-cluster.certificate_authority_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--region", local.aws_region, "--cluster-name", module.eks-cluster.name]
    }
  }
}

provider "aws" {
  region = local.aws_region

  default_tags {
    tags = var.common_tags
  }
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}

provider "kubernetes" {
  alias                  = "eks"
  host                   = local.eks_connection.host
  cluster_ca_certificate = local.eks_connection.cluster_ca_certificate

  exec {
    api_version = local.eks_connection.exec.api_version
    command     = local.eks_connection.exec.command
    args        = local.eks_connection.exec.args
  }
}

provider "helm" {
  alias = "eks"

  kubernetes = local.eks_connection
}
