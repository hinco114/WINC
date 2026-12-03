variable "cloudflare_zone_id" {
  description = "Cloudflare DNS Zone ID입니다. 연결된 Account ID는 자동으로 조회합니다."
  type        = string
  nullable    = false
}

variable "tunnel_name" {
  description = "Cloudflare Zero Trust에 생성할 Tunnel 이름입니다."
  type        = string
  nullable    = false

  validation {
    condition     = trimspace(var.tunnel_name) != ""
    error_message = "tunnel_name에는 비어 있지 않은 Tunnel 이름을 입력하세요."
  }
}

variable "ingress_rules" {
  description = "Cloudflare Tunnel로 노출할 호스트명과 클러스터 내부 서비스 매핑 목록입니다."
  type = list(object({
    hostname      = string
    service       = string
    path          = optional(string)
    no_tls_verify = optional(bool, false)
  }))
  default  = []
  nullable = false
}
