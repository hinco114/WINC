data "authentik_flow" "saml_invalidation" {
  slug = var.saml_invalidation_flow_slug
}

data "authentik_property_mapping_provider_saml" "aws_iam_identity_center" {
  managed_list = [
    "goauthentik.io/providers/saml/upn",
    "goauthentik.io/providers/saml/name",
    "goauthentik.io/providers/saml/email",
    "goauthentik.io/providers/saml/username",
    "goauthentik.io/providers/saml/uid",
    "goauthentik.io/providers/saml/groups",
    "goauthentik.io/providers/saml/ms-windowsaccountname",
  ]
}

data "authentik_property_mapping_provider_saml" "username" {
  managed = "goauthentik.io/providers/saml/username"
}

data "authentik_user" "aws_iam_identity_center" {
  for_each = var.aws_iam_identity_center_usernames
  username = each.key
}

resource "authentik_provider_saml" "aws_iam_identity_center" {
  name                          = "Provider for AWS IAM IdentityCenter"
  authorization_flow            = data.authentik_flow.authorization.id
  invalidation_flow             = data.authentik_flow.saml_invalidation.id
  acs_url                       = var.aws_iam_identity_center_acs_url
  audience                      = var.aws_iam_identity_center_audience
  sp_binding                    = "post"
  signing_kp                    = data.authentik_certificate_key_pair.signing.id
  sign_assertion                = true
  sign_response                 = false
  session_valid_not_on_or_after = "minutes=86400"
  property_mappings             = data.authentik_property_mapping_provider_saml.aws_iam_identity_center.ids
  name_id_mapping               = data.authentik_property_mapping_provider_saml.username.id
}

resource "authentik_application" "aws_iam_identity_center" {
  name               = "AWS IAM IdentityCenter"
  slug               = var.aws_iam_identity_center_slug
  protocol_provider  = tonumber(authentik_provider_saml.aws_iam_identity_center.id)
  policy_engine_mode = "any"
}

resource "authentik_policy_binding" "aws_iam_identity_center" {
  for_each = data.authentik_user.aws_iam_identity_center

  target = authentik_application.aws_iam_identity_center.uuid
  user   = tonumber(each.value.id)
  order  = index(sort(tolist(var.aws_iam_identity_center_usernames)), each.key)
}

data "authentik_provider_saml_metadata" "aws_iam_identity_center" {
  provider_id = tonumber(authentik_provider_saml.aws_iam_identity_center.id)

  depends_on = [authentik_application.aws_iam_identity_center]
}
