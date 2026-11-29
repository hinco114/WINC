variable "argocd_url" {
  description = "경로를 제외한 Argo CD의 HTTPS 기본 URL입니다."
  type        = string
  default     = "https://argocd.hinco.dev"
  nullable    = false

  validation {
    condition     = can(regex("^https://[a-z0-9]([a-z0-9.-]*[a-z0-9])?(:[0-9]+)?/?$", var.argocd_url))
    error_message = "argocd_url에는 경로 없이 소문자 호스트 이름을 사용하는 HTTPS 기본 URL을 입력하세요."
  }
}

variable "argocd_slug" {
  description = "Authentik 애플리케이션의 슬러그, OAuth 클라이언트 ID, Argo CD 접근 그룹 이름의 접두어로 사용합니다."
  type        = string
  default     = "argocd"
  nullable    = false

  validation {
    condition     = can(regex("^[a-z0-9]+(-[a-z0-9]+)*$", var.argocd_slug))
    error_message = "argocd_slug에는 소문자와 숫자를 사용하고, 단어 사이는 하이픈 하나로 구분하세요."
  }
}

variable "argocd_admin_usernames" {
  description = "Argo CD 관리자 권한을 부여할 기존 Authentik 사용자 이름입니다."
  type        = set(string)
  nullable    = false

  validation {
    condition     = length(var.argocd_admin_usernames) > 0
    error_message = "Argo CD 관리자 권한을 부여할 기존 Authentik 사용자 이름을 하나 이상 입력하세요."
  }
}

variable "argocd_viewer_usernames" {
  description = "Argo CD 읽기 전용 권한을 부여할 기존 Authentik 사용자 이름입니다."
  type        = set(string)
  default     = []
  nullable    = false
}

variable "authorization_flow_slug" {
  description = "기존 Authentik Provider의 권한 부여 플로우 슬러그입니다."
  type        = string
  default     = "default-provider-authorization-implicit-consent"
}

variable "invalidation_flow_slug" {
  description = "기존 Authentik Provider의 세션 무효화 플로우 슬러그입니다."
  type        = string
  default     = "default-provider-invalidation-flow"
}

variable "signing_key_name" {
  description = "기존 Authentik OIDC 서명 인증서의 이름입니다."
  type        = string
  default     = "authentik Self-signed Certificate"
}
