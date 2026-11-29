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

  depends_on = [kubernetes_secret_v1.oidc]

  lifecycle {
    precondition {
      condition     = var.oidc == null ? true : trimsuffix(var.oidc.argocd_url, "/") == local.argocd_url
      error_message = "The OIDC application URL must match the Argo CD URL so the registered callback can be used."
    }
  }
}

resource "helm_release" "argocd_apps" {
  count = var.bootstrap_root_app != null ? 1 : 0

  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_version
  namespace  = kubernetes_namespace_v1.argocd.metadata[0].name
  atomic     = true
  wait       = true
  timeout    = 300

  values = [
    yamlencode({
      applications = {
        (var.bootstrap_root_app.name) = {
          namespace  = kubernetes_namespace_v1.argocd.metadata[0].name
          finalizers = ["resources-finalizer.argocd.argoproj.io"]
          project    = "default"
          source = {
            repoURL        = var.bootstrap_root_app.repo_url
            targetRevision = var.bootstrap_root_app.target_revision
            path           = var.bootstrap_root_app.path
          }
          destination = {
            server    = "https://kubernetes.default.svc"
            namespace = kubernetes_namespace_v1.argocd.metadata[0].name
          }
          syncPolicy = {
            automated = {
              prune    = true
              selfHeal = true
            }
          }
        }
      }
    })
  ]

  depends_on = [helm_release.argocd]
}
