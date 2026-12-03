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
  account_id = data.cloudflare_zone.this.account.id
  hostnames  = toset(distinct([for r in var.ingress_rules : r.hostname]))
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
  content = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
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
