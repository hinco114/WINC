locals {
  dsm_url = trimsuffix(var.dsm_url, "/")
}

data "authentik_user" "dsm" {
  for_each = var.dsm_usernames
  username = each.key
}

resource "authentik_provider_oauth2" "dsm" {
  name        = "Provider for ${var.dsm_slug}"
  client_type = "confidential"
  client_id   = var.dsm_slug
  grant_types = [
    "authorization_code",
    "implicit",
    "hybrid",
    "refresh_token",
  ]
  issuer_mode             = "per_provider"
  sub_mode                = "user_username"
  authorization_flow      = data.authentik_flow.authorization.id
  invalidation_flow       = data.authentik_flow.invalidation.id
  signing_key             = data.authentik_certificate_key_pair.signing.id
  property_mappings       = data.authentik_property_mapping_provider_scope.oidc.ids
  access_code_validity    = "minutes=1"
  access_token_validity   = "minutes=5"
  refresh_token_validity  = "days=30"
  refresh_token_threshold = "hours=1"
  logout_method           = "backchannel"
  logout_uri              = "${local.dsm_url}/"

  include_claims_in_id_token = true
  allowed_redirect_uris = [{
    matching_mode     = "strict"
    redirect_uri_type = "authorization"
    url               = local.dsm_url
  }]
}

resource "authentik_application" "dsm" {
  name               = var.dsm_slug
  slug               = var.dsm_slug
  protocol_provider  = tonumber(authentik_provider_oauth2.dsm.id)
  meta_launch_url    = local.dsm_url
  policy_engine_mode = "any"
}

resource "authentik_policy_binding" "dsm" {
  for_each = data.authentik_user.dsm

  target = authentik_application.dsm.uuid
  user   = tonumber(each.value.id)
  order  = index(sort(tolist(var.dsm_usernames)), each.key)
}

data "authentik_provider_oauth2_config" "dsm" {
  provider_id = tonumber(authentik_provider_oauth2.dsm.id)

  depends_on = [authentik_application.dsm]
}
