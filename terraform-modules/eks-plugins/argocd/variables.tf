variable "values_path" {
  description = "Argo CD의 기본 Helm values 파일 경로입니다."
  type        = string
}

variable "argocd_version" {
  description = "Argo CD Helm 차트 버전입니다."
  type        = string
  default     = "10.20.0"
}

variable "argocd_apps_version" {
  description = "루트 Application 등록에 사용하는 argocd-apps Helm 차트 버전입니다."
  type        = string
  default     = "2.0.10"
  nullable    = false
}

variable "bootstrap_root_app" {
  description = "argocd-apps 차트로 자동 등록할 App-of-Apps 루트 Application 설정입니다."
  type = object({
    name            = optional(string, "winc-infra")
    repo_url        = string
    target_revision = optional(string, "main")
    path            = string
  })
  default = null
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

variable "external_hostname" {
  description = "ALB 대신 Cloudflare Tunnel 등으로 Argo CD를 공개할 때 configs.cm.url에 설정할 외부 호스트 이름입니다."
  type        = string
  default     = null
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
