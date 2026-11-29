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
  type = string
}

variable "privateGithubClientSecret" {
  type = string
}

variable "orgGithubClientId" {
  type = string
}

variable "orgGithubClientSecret" {
  type = string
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
