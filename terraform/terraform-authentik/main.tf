locals {
  argocd_url = trimsuffix(var.argocd_url, "/")

  argocd_groups = {
    admins  = var.argocd_admin_usernames
    viewers = var.argocd_viewer_usernames
  }
}

data "authentik_flow" "authorization" {
  slug = var.authorization_flow_slug
}

data "authentik_flow" "invalidation" {
  slug = var.invalidation_flow_slug
}

data "authentik_certificate_key_pair" "signing" {
  name              = var.signing_key_name
  fetch_certificate = false
  fetch_key         = false
}

data "authentik_property_mapping_provider_scope" "oidc" {
  managed_list = [
    "goauthentik.io/providers/oauth2/scope-openid",
    "goauthentik.io/providers/oauth2/scope-profile",
    "goauthentik.io/providers/oauth2/scope-email",
  ]
}

data "authentik_user" "argocd" {
  for_each = setunion(var.argocd_admin_usernames, var.argocd_viewer_usernames)
  username = each.key
}

resource "authentik_group" "argocd" {
  for_each = local.argocd_groups

  name  = "${var.argocd_slug}-${each.key}"
  users = [for username in sort(tolist(each.value)) : tonumber(data.authentik_user.argocd[username].id)]
}

resource "authentik_provider_oauth2" "argocd" {
  name        = "Argo CD (${var.argocd_slug})"
  client_type = "confidential"
  client_id   = var.argocd_slug
  grant_types = [
    "authorization_code",
    "refresh_token",
  ]
  issuer_mode        = "per_provider"
  authorization_flow = data.authentik_flow.authorization.id
  invalidation_flow  = data.authentik_flow.invalidation.id
  signing_key        = data.authentik_certificate_key_pair.signing.id
  property_mappings  = data.authentik_property_mapping_provider_scope.oidc.ids

  include_claims_in_id_token = true
  allowed_redirect_uris = [{
    matching_mode     = "strict"
    redirect_uri_type = "authorization"
    url               = "${local.argocd_url}/auth/callback"
  }]
}

resource "authentik_application" "argocd" {
  name               = "Argo CD"
  slug               = var.argocd_slug
  protocol_provider  = tonumber(authentik_provider_oauth2.argocd.id)
  meta_launch_url    = local.argocd_url
  policy_engine_mode = "any"
}

resource "authentik_policy_binding" "argocd" {
  for_each = authentik_group.argocd

  target = authentik_application.argocd.uuid
  group  = each.value.id
  order  = index(keys(local.argocd_groups), each.key)
}

data "authentik_provider_oauth2_config" "argocd" {
  provider_id = tonumber(authentik_provider_oauth2.argocd.id)

  depends_on = [authentik_application.argocd]
}
