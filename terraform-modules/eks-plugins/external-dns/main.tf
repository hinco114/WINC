terraform {
  required_providers {
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

resource "kubernetes_namespace_v1" "external_dns" {
  metadata {
    name = "external-dns"
  }
}

resource "kubernetes_secret_v1" "cloudflare" {
  metadata {
    name      = "external-dns-cloudflare"
    namespace = kubernetes_namespace_v1.external_dns.metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "external-dns"
    }
  }

  type = "Opaque"
  data_wo = {
    "api-token"     = trimspace(var.cloudflare_api_token)
    "domain-filter" = trimspace(var.domain_name)
  }
  data_wo_revision = var.secret_revision
}
