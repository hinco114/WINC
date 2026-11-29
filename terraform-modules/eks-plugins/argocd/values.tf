locals {
  ingress_class_name = "argocd-alb"
  ingress_enabled    = var.public_ingress != null
  github_org         = try(trimspace(var.github_org), "")
  github_org_enabled = local.github_org != ""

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
        url             = local.ingress_enabled ? "https://${var.public_ingress.hostname}" : "https://localhost:8080"
        "admin.enabled" = tostring(!var.github_sso_enabled)
        "dex.config"    = var.github_sso_enabled ? yamlencode({ connectors = local.github_connectors }) : null
      }
      params = {
        "server.insecure" = tostring(local.ingress_enabled)
      }
      rbac = {
        "policy.default" = "role:authenticated"
        "policy.csv" = join("\n", concat(
          ["p, role:admin, exec, create, */*, allow"],
          var.github_sso_enabled ? ["g, ${var.github_admin_user_id}, role:admin"] : [],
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
