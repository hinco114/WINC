output "vpc" {
  value = module.vpc
}

output "bastion" {
  value = module.bastion
}

output "my_ip_cidr" {
  value = local.my_ip_cidr
}

output "cloudflare_tunnel" {
  description = "활성화된 경우 Cloudflare Tunnel 정보입니다."
  value = var.enable_cloudflare_tunnel ? {
    tunnel_id         = module.cloudflare_tunnel[0].tunnel_id
    tunnel_cname      = module.cloudflare_tunnel[0].tunnel_cname
    hostnames         = module.cloudflare_tunnel[0].hostnames
    wildcard_hostname = module.cloudflare_tunnel[0].wildcard_hostname
  } : null
}

output "shared_alb_ingress_class" {
  description = "활성화된 경우 공용 ALB IngressClass 정보입니다."
  value = local.shared_alb_enabled ? {
    ingress_class_name = module.shared_alb[0].ingress_class_name
    group_name         = module.shared_alb[0].group_name
  } : null
}
