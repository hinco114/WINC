variable "values_path" {
  description = "Path to the base Argo CD Helm values file."
  type        = string
}

variable "argocd_version" {
  description = "Argo CD Helm chart version."
  type        = string
  default     = "10.20.0"
}

variable "public_ingress" {
  description = "Public hostname, issued ACM certificate, and public VPC subnets for the Argo CD ALB."
  type = object({
    hostname        = string
    certificate_arn = string
    subnet_ids      = list(string)
  })
  default = null
}

variable "github_sso_enabled" {
  description = "Whether to configure GitHub OAuth in Dex."
  type        = bool
  default     = false
}

variable "github_org" {
  description = "GitHub organization for the optional organization connector."
  type        = string
  default     = null
}

variable "github_admin_user_id" {
  description = "Numeric GitHub user ID granted the Argo CD administrator role."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_admin_user_id))
    error_message = "github_admin_user_id must be a numeric GitHub user ID."
  }
}

variable "github_oauth" {
  description = "Credentials for the GitHub connectors."
  type = object({
    private_client_id     = string
    private_client_secret = string
    org_client_id         = optional(string)
    org_client_secret     = optional(string)
  })
  default   = null
  sensitive = true
  ephemeral = true

  validation {
    condition = !var.github_sso_enabled || (
      try(trimspace(var.github_oauth.private_client_id) != "" && trimspace(var.github_oauth.private_client_secret) != "", false) &&
      (try(trimspace(var.github_org), "") == "" ||
      try(trimspace(var.github_oauth.org_client_id) != "" && trimspace(var.github_oauth.org_client_secret) != "", false))
    )
    error_message = "GitHub SSO requires a private OAuth client ID and secret. The organization connector also requires its own ID and secret."
  }
}

variable "github_oauth_revision" {
  description = "Increase to apply updated write-only OAuth credentials."
  type        = number
  default     = 1

  validation {
    condition     = var.github_oauth_revision >= 1 && floor(var.github_oauth_revision) == var.github_oauth_revision
    error_message = "github_oauth_revision must be a positive integer."
  }
}
