output "argocd_oidc" {
  description = "Non-secret Argo CD OIDC configuration."
  value = {
    argocd_url   = local.argocd_url
    issuer       = data.authentik_provider_oauth2_config.argocd.issuer_url
    client_id    = authentik_provider_oauth2.argocd.client_id
    admin_group  = authentik_group.argocd["admins"].name
    viewer_group = authentik_group.argocd["viewers"].name
  }
}

output "argocd_client_secret" {
  description = "OIDC client secret for Argo CD. Stored in this Terraform state."
  value       = authentik_provider_oauth2.argocd.client_secret
  sensitive   = true
}

output "aws_iam_identity_center_saml" {
  description = "Non-secret AWS IAM Identity Center SAML endpoints."
  value = {
    application_slug = authentik_application.aws_iam_identity_center.slug
    sso_post_url     = authentik_provider_saml.aws_iam_identity_center.url_sso_post
    sso_redirect_url = authentik_provider_saml.aws_iam_identity_center.url_sso_redirect
    sso_init_url     = authentik_provider_saml.aws_iam_identity_center.url_sso_init
    slo_post_url     = authentik_provider_saml.aws_iam_identity_center.url_slo_post
    slo_redirect_url = authentik_provider_saml.aws_iam_identity_center.url_slo_redirect
  }
}

output "aws_iam_identity_center_saml_metadata" {
  description = "SAML IdP metadata XML for AWS IAM Identity Center."
  value       = data.authentik_provider_saml_metadata.aws_iam_identity_center.metadata
}

output "dsm_oidc" {
  description = "Non-secret Synology DSM OIDC configuration."
  value = {
    dsm_url       = local.dsm_url
    issuer        = data.authentik_provider_oauth2_config.dsm.issuer_url
    authorize_url = data.authentik_provider_oauth2_config.dsm.authorize_url
    token_url     = data.authentik_provider_oauth2_config.dsm.token_url
    user_info_url = data.authentik_provider_oauth2_config.dsm.user_info_url
    jwks_url      = data.authentik_provider_oauth2_config.dsm.jwks_url
    client_id     = authentik_provider_oauth2.dsm.client_id
  }
}

output "dsm_client_secret" {
  description = "OIDC client secret for Synology DSM. Stored in this Terraform state."
  value       = authentik_provider_oauth2.dsm.client_secret
  sensitive   = true
}
