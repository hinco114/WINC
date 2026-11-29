variable "external_secrets_version" {
  description = "External Secrets Operator Helm 차트 버전입니다."
  type        = string
  default     = "2.15.0"
  nullable    = false
}

variable "ghcr_pull_secret" {
  description = "GitHub App으로 GHCR 이미지 풀 시크릿을 자동 발급·동기화하기 위한 설정입니다."
  type = object({
    app_id       = string
    install_id   = string
    key_revision = optional(number, 1)
    secret_name  = optional(string, "github-image-pull")
  })
  default = null

  validation {
    condition = var.ghcr_pull_secret == null ? true : (
      can(regex("^[0-9]+$", trimspace(var.ghcr_pull_secret.app_id))) &&
      can(regex("^[0-9]+$", trimspace(var.ghcr_pull_secret.install_id))) &&
      var.ghcr_pull_secret.key_revision >= 1 &&
      floor(var.ghcr_pull_secret.key_revision) == var.ghcr_pull_secret.key_revision
    )
    error_message = "GHCR GitHub App 설정에는 숫자 형식의 app_id, install_id와 양의 정수인 key_revision이 필요합니다."
  }
}

variable "ghcr_github_app_private_key" {
  description = "GHCR GitHub App의 쓰기 전용 Private Key PEM 내용입니다."
  type        = string
  default     = null
  sensitive   = true
  ephemeral   = true

  validation {
    condition     = var.ghcr_pull_secret == null || try(trimspace(var.ghcr_github_app_private_key) != "", false)
    error_message = "GHCR GitHub App을 설정하려면 Private Key 내용이 필요합니다."
  }
}
