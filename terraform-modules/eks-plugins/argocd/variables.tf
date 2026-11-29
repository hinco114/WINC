variable "values_path" {
  description = "Argo CD의 기본 Helm values 파일 경로입니다."
  type        = string
}

variable "argocd_version" {
  description = "Argo CD Helm 차트 버전입니다."
  type        = string
  default     = "10.20.0"
}

variable "public_ingress" {
  description = "Argo CD ALB에 사용할 공개 호스트 이름, 발급된 ACM 인증서, VPC 퍼블릭 서브넷입니다."
  type = object({
    hostname        = string
    certificate_arn = string
    subnet_ids      = list(string)
  })
  default = null
}

variable "github_sso_enabled" {
  description = "Dex에 GitHub OAuth를 설정할지 여부입니다."
  type        = bool
  default     = false
}

variable "github_org" {
  description = "선택적으로 설정하는 조직 로그인 커넥터에서 사용할 GitHub 조직입니다."
  type        = string
  default     = null
}

variable "github_admin_user_id" {
  description = "Argo CD 관리자 역할을 부여할 숫자 형식의 GitHub 사용자 ID입니다."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_admin_user_id))
    error_message = "github_admin_user_id에는 숫자 형식의 GitHub 사용자 ID를 입력하세요."
  }
}

variable "github_oauth" {
  description = "GitHub 로그인 커넥터의 자격 증명입니다."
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
    error_message = "GitHub SSO에는 개인용 OAuth 앱의 클라이언트 ID와 시크릿이 필요합니다. 조직 로그인을 쓰려면 조직용 앱의 ID와 시크릿도 입력하세요."
  }
}

variable "github_oauth_revision" {
  description = "쓰기 전용 OAuth 자격 증명의 변경을 적용할 때 올리는 리비전 번호입니다."
  type        = number
  default     = 1

  validation {
    condition     = var.github_oauth_revision >= 1 && floor(var.github_oauth_revision) == var.github_oauth_revision
    error_message = "github_oauth_revision에는 양의 정수를 입력하세요."
  }
}

variable "oidc" {
  description = "직접 OIDC 연동 설정과 Argo CD 접근 권한에 사용할 Authentik 그룹입니다."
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

  validation {
    condition     = var.oidc == null || !var.github_sso_enabled
    error_message = "Argo CD 로그인에는 직접 OIDC와 GitHub Dex SSO 중 하나만 설정하세요."
  }

  validation {
    condition = var.oidc == null ? true : (
      startswith(var.oidc.issuer, "https://") && trimspace(var.oidc.client_id) != "" &&
      var.oidc.admin_group != var.oidc.viewer_group &&
      alltrue([for group in [var.oidc.admin_group, var.oidc.viewer_group] : can(regex("^[^,\\r\\n]+$", trimspace(group)))]) &&
      var.oidc.secret_revision >= 1 && floor(var.oidc.secret_revision) == var.oidc.secret_revision
    )
    error_message = "직접 OIDC 연동에는 HTTPS 발급자 URL, 클라이언트 ID, 서로 다른 RBAC 그룹 두 개, 양의 정수인 시크릿 리비전이 필요합니다."
  }
}

variable "oidc_client_secret" {
  description = "직접 OIDC 연동에 사용하는 쓰기 전용 클라이언트 시크릿입니다."
  type        = string
  default     = null
  sensitive   = true
  ephemeral   = true

  validation {
    condition     = var.oidc == null || try(trimspace(var.oidc_client_secret) != "", false)
    error_message = "직접 OIDC를 사용하려면 OIDC 클라이언트 시크릿을 입력하세요."
  }
}
