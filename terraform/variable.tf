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

variable "argocd_github_sso" {
  description = "Dex를 통한 GitHub OAuth를 활성화하고 Argo CD 기본 관리자 계정을 비활성화할지 여부입니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "argocd_github_org" {
  description = "선택적으로 추가하는 두 번째 Dex 커넥터에서 사용할 GitHub 조직입니다."
  type        = string
  default     = null
}

variable "argocd_github_admin_user_id" {
  description = "Argo CD 관리자 역할을 부여할 숫자 형식의 GitHub 사용자 ID입니다. 기본값은 hinco114의 ID입니다."
  type        = string
  default     = "19554055"
  nullable    = false
}

variable "argocd_github_oauth_revision" {
  description = "Argo CD의 GitHub OAuth 자격 증명을 교체하거나 활성화된 커넥터를 변경할 때 올리는 리비전 번호입니다."
  type        = number
  default     = 1
  nullable    = false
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
