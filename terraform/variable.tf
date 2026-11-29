variable "tag_prefix" {
  type    = string
  default = "WINC"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default = {
    Environment = "production"
    Project     = "WINC"
    ManagedBy   = "terraform"
    Owner       = "hinco"
  }
}

variable "privateGithubClientId" {
  type      = string
  default   = null
  ephemeral = true
}

variable "privateGithubClientSecret" {
  type      = string
  default   = null
  sensitive = true
  ephemeral = true
}

variable "orgGithubClientId" {
  type      = string
  default   = null
  ephemeral = true
}

variable "orgGithubClientSecret" {
  type      = string
  default   = null
  sensitive = true
  ephemeral = true
}

variable "cloudflare_zone_id" {
  type = string
}

variable "cloudflare_email" {
  type = string
}

variable "cloudflare_api_token" {
  type = string
}

variable "domain_name" {
  type = string
}

variable "subject_alternative_names" {
  type    = list(string)
  default = []
}

variable "tailscale_authkey_parameter_name" {
  type        = string
  default     = "/winc/tailscale/authkey"
  nullable    = false
  description = "SSM SecureString parameter name that contains Tailscale auth key"
}

variable "enable_external_secrets" {
  description = "Install External Secrets Operator after the EKS cluster is available."
  type        = bool
  default     = false
  nullable    = false
}

variable "enable_argocd" {
  description = "Install Argo CD after the EKS cluster is available."
  type        = bool
  default     = false
  nullable    = false
}

variable "argocd_public_ingress" {
  description = "Expose Argo CD through a public EKS Auto Mode ALB."
  type        = bool
  default     = false
  nullable    = false
}

variable "argocd_hostname" {
  description = "DNS hostname covered by the ACM certificate for the public Argo CD ingress."
  type        = string
  default     = "argocd.hinco.dev"
  nullable    = false

  validation {
    condition     = length(var.argocd_hostname) <= 253 && can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.argocd_hostname))
    error_message = "argocd_hostname must be a lowercase DNS hostname without a scheme, port, or path."
  }
}

variable "argocd_github_sso" {
  description = "Enable GitHub OAuth through Dex and disable the built-in Argo CD admin account."
  type        = bool
  default     = false
  nullable    = false
}

variable "argocd_github_org" {
  description = "GitHub organization for the optional second Dex connector."
  type        = string
  default     = null
}

variable "argocd_github_admin_user_id" {
  description = "Numeric GitHub user ID granted the Argo CD administrator role. Defaults to hinco114."
  type        = string
  default     = "19554055"
  nullable    = false
}

variable "argocd_github_oauth_revision" {
  description = "Increase when rotating Argo CD GitHub OAuth credentials or changing the enabled connectors."
  type        = number
  default     = 1
  nullable    = false
}
