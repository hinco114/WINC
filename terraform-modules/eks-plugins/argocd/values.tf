locals {
  ingress_class_name = "argocd-alb"
  ingress_enabled    = var.public_ingress != null
  argocd_url         = local.ingress_enabled ? "https://${var.public_ingress.hostname}" : "https://localhost:8080"
  github_org         = try(trimspace(var.github_org), "")
  github_org_enabled = local.github_org != ""
  oidc_enabled       = var.oidc != null
  disable_admin      = var.github_sso_enabled || try(var.oidc.disable_local_admin, false)

  github_connectors = concat([{
    type = "github"
    id   = "private-github"
    name = "private-GitHub"
    config = {
      clientID     = "$github-secret:privateGithubClientId"
      clientSecret = "$github-secret:privateGithubClientSecret"
    }
    }], local.github_org_enabled ? [{
    type = "github"
    id   = "org-github"
    name = "org-GitHub"
    config = {
      clientID     = "$github-secret:orgGithubClientId"
      clientSecret = "$github-secret:orgGithubClientSecret"
      orgs         = [{ name = local.github_org }]
    }
  }] : [])

  ingress_class_objects = local.ingress_enabled ? [
    yamlencode({
      apiVersion = "eks.amazonaws.com/v1"
      kind       = "IngressClassParams"
      metadata   = { name = local.ingress_class_name }
      spec = {
        scheme          = "internet-facing"
        targetType      = "ip"
        certificateARNs = [var.public_ingress.certificate_arn]
        subnets         = { ids = var.public_ingress.subnet_ids }
        namespaceSelector = {
          matchLabels = { "kubernetes.io/metadata.name" = "argocd" }
        }
      }
    }),
    yamlencode({
      apiVersion = "networking.k8s.io/v1"
      kind       = "IngressClass"
      metadata   = { name = local.ingress_class_name }
      spec = {
        controller = "eks.amazonaws.com/alb"
        parameters = {
          apiGroup = "eks.amazonaws.com"
          kind     = "IngressClassParams"
          name     = local.ingress_class_name
        }
      }
    }),
  ] : []

  chart_values = {
    configs = {
      cm = {
        url             = local.argocd_url
        "admin.enabled" = tostring(!local.disable_admin)
        "dex.config"    = var.github_sso_enabled ? yamlencode({ connectors = local.github_connectors }) : null
        "oidc.config" = local.oidc_enabled ? yamlencode({
          name                   = "Authentik"
          issuer                 = var.oidc.issuer
          clientID               = var.oidc.client_id
          clientSecret           = "$argocd-oidc:clientSecret"
          requestedScopes        = ["openid", "profile", "email"]
          requestedIDTokenClaims = { groups = { essential = true } }
        }) : null
      }
      params = {
        "server.insecure" = tostring(local.ingress_enabled)
      }
      rbac = {
        "policy.default" = "role:authenticated"
        "policy.csv" = join("\n", concat(
          ["p, role:admin, exec, create, */*, allow"],
          var.github_sso_enabled ? ["g, ${var.github_admin_user_id}, role:admin"] : [],
          local.oidc_enabled ? [
            "g, ${var.oidc.admin_group}, role:admin",
            "g, ${var.oidc.viewer_group}, role:readonly",
          ] : [],
        ))
      }
    }
    dex = { enabled = var.github_sso_enabled }
    server = {
      ingress = {
        enabled          = local.ingress_enabled
        ingressClassName = local.ingress_enabled ? local.ingress_class_name : ""
        hostname         = local.ingress_enabled ? var.public_ingress.hostname : ""
      }
    }
    extraObjects = local.ingress_class_objects
  }
}
