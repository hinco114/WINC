terraform {
  required_providers {
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

resource "kubernetes_manifest" "eks_auto_alb_params" {
  manifest = {
    apiVersion = "eks.amazonaws.com/v1"
    kind       = "IngressClassParams"
    metadata = {
      name = var.ingress_class_name
    }
    spec = {
      scheme = "internet-facing"
      group = {
        name = var.group_name
      }
      targetType      = "ip"
      certificateARNs = [var.certificate_arn]
      subnets = {
        ids = var.subnet_ids
      }
    }
  }
}

resource "kubernetes_ingress_class_v1" "eks_auto_alb" {
  metadata {
    name = var.ingress_class_name
  }

  spec {
    controller = "eks.amazonaws.com/alb"

    parameters {
      api_group = "eks.amazonaws.com"
      kind      = "IngressClassParams"
      name      = var.ingress_class_name
    }
  }

  depends_on = [kubernetes_manifest.eks_auto_alb_params]
}
