variable "domain_name" {
  description = "ExternalDNS가 관리할 Cloudflare 도메인 필터입니다."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.domain_name) != ""
    error_message = "domain_name에는 비어 있지 않은 도메인 이름을 입력하세요."
  }
}

variable "cloudflare_api_token" {
  description = "ExternalDNS가 Cloudflare DNS 레코드를 관리하는 데 사용하는 쓰기 전용 API 토큰입니다."
  type        = string
  sensitive   = true
  ephemeral   = true
  nullable    = false

  validation {
    condition     = trimspace(var.cloudflare_api_token) != ""
    error_message = "cloudflare_api_token에는 비어 있지 않은 API 토큰을 입력하세요."
  }
}

variable "secret_revision" {
  description = "ExternalDNS Cloudflare 시크릿 값을 교체할 때 올리는 쓰기 전용 리비전 번호입니다."
  type        = number
  default     = 1
  nullable    = false

  validation {
    condition     = var.secret_revision >= 1 && floor(var.secret_revision) == var.secret_revision
    error_message = "secret_revision에는 양의 정수를 입력하세요."
  }
}
