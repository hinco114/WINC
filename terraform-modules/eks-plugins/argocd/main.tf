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

resource "kubernetes_namespace_v1" "argocd" {
  metadata {
    name = "argocd"
  }
}

resource "kubernetes_secret_v1" "github" {
  count = var.github_sso_enabled ? 1 : 0

  metadata {
    name      = "github-secret"
    namespace = kubernetes_namespace_v1.argocd.metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "argocd"
    }
  }

  type = "Opaque"
  data_wo = merge({
    privateGithubClientId     = var.github_oauth.private_client_id
    privateGithubClientSecret = var.github_oauth.private_client_secret
    }, local.github_org_enabled ? {
    orgGithubClientId     = var.github_oauth.org_client_id
    orgGithubClientSecret = var.github_oauth.org_client_secret
  } : {})
  data_wo_revision = var.github_oauth_revision
}

resource "kubernetes_secret_v1" "oidc" {
  count = local.oidc_enabled ? 1 : 0

  metadata {
    name      = "argocd-oidc"
    namespace = kubernetes_namespace_v1.argocd.metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "argocd"
    }
  }

  type             = "Opaque"
  data_wo          = { clientSecret = var.oidc_client_secret }
  data_wo_revision = var.oidc.secret_revision
}

resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.argocd_version
  namespace  = kubernetes_namespace_v1.argocd.metadata[0].name
  atomic     = true
  wait       = true
  timeout    = 600

  values = [
    file(var.values_path),
    yamlencode(local.chart_values),
  ]

  depends_on = [kubernetes_secret_v1.github, kubernetes_secret_v1.oidc]

  lifecycle {
    precondition {
      condition     = var.oidc == null ? true : trimsuffix(var.oidc.argocd_url, "/") == local.argocd_url
      error_message = "The OIDC application URL must match the Argo CD URL so the registered callback can be used."
    }
  }
}
