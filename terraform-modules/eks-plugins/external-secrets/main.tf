terraform {
  required_providers {
    helm = {
      source = "hashicorp/helm"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

locals {
  ghcr_enabled     = var.ghcr_pull_secret != null
  ghcr_secret_name = local.ghcr_enabled ? var.ghcr_pull_secret.secret_name : "github-image-pull"
}

resource "kubernetes_namespace_v1" "external_secrets" {
  metadata {
    name = "external-secrets"
  }
}

resource "helm_release" "external_secrets" {
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  version    = var.external_secrets_version
  namespace  = kubernetes_namespace_v1.external_secrets.metadata[0].name
  atomic     = true
  wait       = true
  timeout    = 600

  values = [yamlencode({ installCRDs = true })]
}

resource "kubernetes_secret_v1" "ghcr_github_app" {
  count = local.ghcr_enabled ? 1 : 0

  metadata {
    name      = "github-app-pem"
    namespace = kubernetes_namespace_v1.external_secrets.metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "external-secrets"
    }
  }

  type = "Opaque"
  data_wo = {
    "private-key" = var.ghcr_github_app_private_key
  }
  data_wo_revision = var.ghcr_pull_secret.key_revision
}

resource "helm_release" "ghcr_pull_secret" {
  count = local.ghcr_enabled ? 1 : 0

  name      = "ghcr-pull-secret"
  chart     = "${path.module}/charts/ghcr-pull-secret"
  namespace = kubernetes_namespace_v1.external_secrets.metadata[0].name
  atomic    = true
  wait      = true
  timeout   = 300

  values = [
    yamlencode({
      secretName                = local.ghcr_secret_name
      appID                     = trimspace(var.ghcr_pull_secret.app_id)
      installID                 = trimspace(var.ghcr_pull_secret.install_id)
      privateKeySecretName      = kubernetes_secret_v1.ghcr_github_app[0].metadata[0].name
      privateKeySecretNamespace = kubernetes_namespace_v1.external_secrets.metadata[0].name
      privateKeySecretKey       = "private-key"
    })
  ]

  depends_on = [
    helm_release.external_secrets,
    kubernetes_secret_v1.ghcr_github_app,
  ]
}
