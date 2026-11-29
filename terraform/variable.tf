variable "tag_prefix" {
  type    = string
  default = "WINC"
}

variable "common_tags" {
  description = "모든 리소스에 적용할 공통 태그입니다."
  type        = map(string)
  default = {
    Environment = "production"
    Project     = "WINC"
    ManagedBy   = "terraform"
    Owner       = "hinco"
  }
}

variable "cloudflare_zone_id" {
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
  description = "Tailscale 인증 키를 저장한 SSM SecureString 파라미터 이름입니다."
}

variable "enable_external_secrets" {
  description = "EKS 클러스터가 준비된 뒤 External Secrets Operator를 설치할지 여부입니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "enable_argocd" {
  description = "EKS 클러스터가 준비된 뒤 Argo CD를 설치할지 여부입니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "argocd_public_ingress" {
  description = "EKS Auto Mode의 공개 ALB를 통해 Argo CD에 접속할 수 있도록 할지 여부입니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "argocd_hostname" {
  description = "Argo CD 공개 Ingress에 사용하는 ACM 인증서가 적용되는 DNS 호스트 이름입니다."
  type        = string
  default     = "argocd.hinco.dev"
  nullable    = false

  validation {
    condition     = length(var.argocd_hostname) <= 253 && can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.argocd_hostname))
    error_message = "argocd_hostname에는 스킴, 포트, 경로를 제외한 소문자 DNS 호스트 이름을 입력하세요."
  }
}

variable "argocd_oidc" {
  description = "Argo CD의 직접 OIDC 연동 설정입니다. terraform-authentik의 argocd_oidc 출력값을 사용합니다."
  type = object({
    argocd_url          = string
    issuer              = string
    client_id           = string
    admin_group         = string
    viewer_group        = string
    disable_local_admin = optional(bool, false)
    secret_revision     = optional(number, 1)
  })
  default = null
}

variable "argocd_oidc_client_secret" {
  description = "plan과 apply를 실행할 때 Argo CD에 전달하는 OIDC 클라이언트 시크릿입니다."
  type        = string
  default     = null
  sensitive   = true
  ephemeral   = true
}
