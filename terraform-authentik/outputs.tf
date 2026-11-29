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
