terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.0"
    }
    kubernetes = {
      source = "hashicorp/kubernetes"
    }
  }
}

data "cloudflare_zone" "this" {
  zone_id = var.cloudflare_zone_id
}

locals {
  account_id        = data.cloudflare_zone.this.account.id
  tunnel_cname      = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
  hostnames         = toset(distinct([for r in var.ingress_rules : r.hostname]))
  wildcard_hostname = var.wildcard_domain != null && trimspace(var.wildcard_domain) != "" ? "*.${trimspace(var.wildcard_domain)}" : null
}

resource "cloudflare_zero_trust_tunnel_cloudflared" "this" {
  account_id = local.account_id
  name       = var.tunnel_name
  config_src = "cloudflare"
}

resource "cloudflare_zero_trust_tunnel_cloudflared_config" "this" {
  account_id = local.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
  source     = "cloudflare"

  config = {
    ingress = concat(
      [
        for rule in var.ingress_rules : merge(
          {
            hostname = rule.hostname
            service  = rule.service
          },
          rule.path != null ? { path = rule.path } : {},
          rule.no_tls_verify ? { origin_request = { no_tls_verify = true } } : {},
        )
      ],
      local.wildcard_hostname != null ? [
        {
          hostname = local.wildcard_hostname
          service  = var.wildcard_service
        }
      ] : [],
      [
        {
          service = "http_status:404"
        }
      ],
    )
  }
}

resource "cloudflare_dns_record" "tunnel" {
  for_each = local.hostnames

  zone_id = var.cloudflare_zone_id
  name    = each.key
  type    = "CNAME"
  content = local.tunnel_cname
  proxied = true
  ttl     = 1
  comment = "Cloudflare Tunnel (${var.tunnel_name})"
}

data "cloudflare_zero_trust_tunnel_cloudflared_token" "this" {
  account_id = local.account_id
  tunnel_id  = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

resource "kubernetes_namespace_v1" "cloudflared" {
  metadata {
    name = "cloudflared"
  }
}

resource "kubernetes_secret_v1" "tunnel_token" {
  metadata {
    name      = "cloudflare-tunnel-token"
    namespace = kubernetes_namespace_v1.cloudflared.metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "cloudflared"
    }
  }

  type = "Opaque"
  data = {
    token = data.cloudflare_zero_trust_tunnel_cloudflared_token.this.token
  }
}

resource "kubernetes_namespace_v1" "traefik" {
  count = var.create_traefik_endpoint_configmap ? 1 : 0

  metadata {
    name = "traefik"
  }
}

resource "kubernetes_config_map_v1" "traefik_tunnel_endpoint" {
  count = var.create_traefik_endpoint_configmap ? 1 : 0

  metadata {
    name      = "cloudflare-tunnel-endpoint"
    namespace = kubernetes_namespace_v1.traefik[0].metadata[0].name
    labels = {
      "app.kubernetes.io/part-of" = "traefik"
    }
  }

  data = {
    "tunnel-cname" = local.tunnel_cname
  }
}
