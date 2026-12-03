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
  description = "Cloudflare Tunnel에 직접 연결할 호스트명과 클러스터 내부 서비스 매핑 목록입니다. 지정한 호스트명은 Terraform이 DNS CNAME도 함께 관리합니다."
  type = list(object({
    hostname      = string
    service       = string
    path          = optional(string)
    no_tls_verify = optional(bool, false)
  }))
  default  = []
  nullable = false
}

variable "wildcard_domain" {
  description = "와일드카드(*.domain) 트래픽을 클러스터 내부 Ingress Controller(Traefik 등)로 전달할 기본 도메인입니다. 설정 시 개별 호스트 DNS는 ExternalDNS가 관리합니다."
  type        = string
  default     = null
}

variable "wildcard_service" {
  description = "와일드카드(*.domain) 트래픽을 전달할 클러스터 내부 ClusterIP 서비스 URL입니다."
  type        = string
  default     = "http://traefik.traefik.svc.cluster.local:80"
  nullable    = false
}

variable "create_traefik_endpoint_configmap" {
  description = "Traefik이 Ingress status에 Tunnel CNAME을 자동 기록할 수 있도록 traefik 네임스페이스에 cloudflare-tunnel-endpoint ConfigMap을 생성할지 여부입니다."
  type        = bool
  default     = true
  nullable    = false
}
