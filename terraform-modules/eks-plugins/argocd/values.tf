locals {
  alb_ingress_enabled    = var.public_ingress != null
  tunnel_ingress_enabled = var.tunnel_ingress != null
  ingress_enabled        = local.alb_ingress_enabled || local.tunnel_ingress_enabled

  ingress_hostname   = local.alb_ingress_enabled ? var.public_ingress.hostname : (local.tunnel_ingress_enabled ? var.tunnel_ingress.hostname : "")
  ingress_class_name = local.alb_ingress_enabled ? var.public_ingress.ingress_class_name : (local.tunnel_ingress_enabled ? var.tunnel_ingress.ingress_class_name : "")
  ingress_annotations = local.tunnel_ingress_enabled ? {
    "external-dns.alpha.kubernetes.io/cloudflare-proxied" = "true"
  } : {}

  argocd_url    = local.ingress_enabled ? "https://${local.ingress_hostname}" : (var.external_hostname != null ? "https://${var.external_hostname}" : "https://localhost:8080")
  oidc_enabled  = var.oidc != null
  disable_admin = try(var.oidc.disable_local_admin, false)

  ingress_class_objects = local.alb_ingress_enabled && var.public_ingress.create_ingress_class ? [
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
          local.oidc_enabled ? [
            "g, ${var.oidc.admin_group}, role:admin",
            "g, ${var.oidc.viewer_group}, role:readonly",
          ] : [],
        ))
      }
    }
    dex = { enabled = false }
    server = {
      ingress = {
        enabled          = local.ingress_enabled
        ingressClassName = local.ingress_class_name
        hostname         = local.ingress_hostname
        annotations      = local.ingress_annotations
      }
    }
    extraObjects = local.ingress_class_objects
  }
}
