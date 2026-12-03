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
  description = "EKS 클러스터가 준비된 뒤 external-secrets 네임스페이스와 GHCR GitHub App 쓰기 전용 시크릿을 구성할지 여부입니다. ESO 컨트롤러 설치는 Argo CD가 담당합니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "ghcr_github_app_id" {
  description = "GHCR Private 이미지 pull용 GitHub App ID입니다. install_id 및 private_key_path와 함께 설정하면 자동으로 구성됩니다."
  type        = string
  default     = null

  validation {
    condition     = try(trimspace(var.ghcr_github_app_id), "") == "" || can(regex("^[0-9]+$", trimspace(var.ghcr_github_app_id)))
    error_message = "ghcr_github_app_id에는 숫자 형식의 GitHub App ID를 입력하세요."
  }
}

variable "ghcr_github_app_install_id" {
  description = "GHCR Private 이미지 pull용 GitHub App Installation ID입니다."
  type        = string
  default     = null

  validation {
    condition     = try(trimspace(var.ghcr_github_app_install_id), "") == "" || can(regex("^[0-9]+$", trimspace(var.ghcr_github_app_install_id)))
    error_message = "ghcr_github_app_install_id에는 숫자 형식의 Installation ID를 입력하세요."
  }
}

variable "ghcr_github_app_private_key_path" {
  description = "GHCR Private 이미지 pull용 GitHub App Private Key(.pem) 파일 경로입니다."
  type        = string
  default     = null

  validation {
    condition     = try(trimspace(var.ghcr_github_app_private_key_path), "") == "" || fileexists(pathexpand(trimspace(var.ghcr_github_app_private_key_path)))
    error_message = "ghcr_github_app_private_key_path에 지정한 키 파일이 존재하지 않습니다."
  }

  validation {
    condition = (
      (try(trimspace(var.ghcr_github_app_id), "") == "" && try(trimspace(var.ghcr_github_app_install_id), "") == "" && try(trimspace(var.ghcr_github_app_private_key_path), "") == "") ||
      (try(trimspace(var.ghcr_github_app_id), "") != "" && try(trimspace(var.ghcr_github_app_install_id), "") != "" && try(trimspace(var.ghcr_github_app_private_key_path), "") != "")
    )
    error_message = "GHCR GitHub App 자동 구성을 사용하려면 ghcr_github_app_id, ghcr_github_app_install_id, ghcr_github_app_private_key_path 세 값을 모두 설정하거나 모두 비워 두세요."
  }
}

variable "ghcr_github_app_key_revision" {
  description = "GHCR GitHub App Private Key를 교체할 때 올리는 쓰기 전용 리비전 번호입니다."
  type        = number
  default     = 1
  nullable    = false

  validation {
    condition     = var.ghcr_github_app_key_revision >= 1 && floor(var.ghcr_github_app_key_revision) == var.ghcr_github_app_key_revision
    error_message = "ghcr_github_app_key_revision에는 양의 정수를 입력하세요."
  }
}

variable "enable_external_dns" {
  description = "EKS 클러스터가 준비된 뒤 external-dns 네임스페이스와 Cloudflare 쓰기 전용 시크릿을 구성할지 여부입니다. 컨트롤러 설치는 Argo CD가 담당합니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "external_dns_secret_revision" {
  description = "ExternalDNS용 Cloudflare 시크릿을 교체할 때 올리는 쓰기 전용 리비전 번호입니다."
  type        = number
  default     = 1
  nullable    = false

  validation {
    condition     = var.external_dns_secret_revision >= 1 && floor(var.external_dns_secret_revision) == var.external_dns_secret_revision
    error_message = "external_dns_secret_revision에는 양의 정수를 입력하세요."
  }
}

variable "enable_cloudflare_tunnel" {
  description = "EKS 클러스터가 준비된 뒤 Cloudflare Tunnel과 라우팅·DNS·토큰 시크릿을 구성할지 여부입니다. cloudflared 파드는 Argo CD가 배포합니다."
  type        = bool
  default     = false
  nullable    = false
}

variable "cloudflare_tunnel_wildcard_ingress" {
  description = "와일드카드(*.domain_name) 트래픽을 클러스터 내부 Traefik(ClusterIP)으로 전달하고, traefik 네임스페이스에 Tunnel CNAME ConfigMap을 생성할지 여부입니다."
  type        = bool
  default     = true
  nullable    = false
}

variable "cloudflare_tunnel_expose_argocd" {
  description = "Cloudflare Tunnel을 통해 argocd.<domain_name>을 노출할지 여부입니다. cloudflare_tunnel_wildcard_ingress=true이면 Traefik Ingress + ExternalDNS로 노출하고, false이면 Tunnel이 argocd-server로 직접 연결합니다."
  type        = bool
  default     = false
  nullable    = false

  validation {
    condition     = !(var.cloudflare_tunnel_expose_argocd && var.argocd_public_ingress)
    error_message = "cloudflare_tunnel_expose_argocd와 argocd_public_ingress는 동시에 활성화할 수 없습니다."
  }
}

variable "cloudflare_tunnel_ingress_rules" {
  description = "Cloudflare Tunnel에 직접 연결할 호스트명-서비스 라우팅 규칙 목록입니다. 와일드카드+Traefik 방식을 쓸 때는 비워 두고 Kubernetes Ingress로 관리하세요."
  type = list(object({
    hostname      = string
    service       = string
    path          = optional(string)
    no_tls_verify = optional(bool, false)
  }))
  default  = []
  nullable = false
}

variable "enable_shared_alb_ingress_class" {
  description = "필요한 Ingress만 선택적으로 공유 AWS ALB를 사용할 수 있도록 공용 IngressClass(eks-auto-alb)와 IngressClassParams를 등록할지 여부입니다. 참조하는 Ingress가 없으면 AWS ALB는 생성되지 않습니다."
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
  description = "Argo CD 공개 Ingress에 사용하는 DNS 호스트 이름입니다. 비워 두면 argocd.<domain_name>을 사용합니다."
  type        = string
  default     = null

  validation {
    condition     = var.argocd_hostname == null || (length(var.argocd_hostname) <= 253 && can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.argocd_hostname)))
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

variable "enable_argocd_infra_bootstrap" {
  description = "Argo CD 설치 시 argocd-apps 차트로 인프라 루트 Application(winc-infra)을 자동 등록할지 여부입니다."
  type        = bool
  default     = true
  nullable    = false
}

variable "argocd_infra_repo_url" {
  description = "Argo CD 인프라 루트 Application이 동기화할 Git 저장소 URL입니다."
  type        = string
  default     = "https://github.com/hinco114/WINC.git"
  nullable    = false
}

variable "argocd_infra_target_revision" {
  description = "Argo CD 인프라 루트 Application이 추적할 Git 브랜치 또는 태그입니다."
  type        = string
  default     = "main"
  nullable    = false
}
