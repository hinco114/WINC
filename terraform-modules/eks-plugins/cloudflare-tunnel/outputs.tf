output "tunnel_id" {
  description = "생성된 Cloudflare Tunnel ID입니다."
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

output "tunnel_cname" {
  description = "Cloudflare Tunnel CNAME 대상 호스트명입니다."
  value       = local.tunnel_cname
}

output "hostnames" {
  description = "Terraform이 직접 DNS 레코드를 생성한 호스트명 목록입니다."
  value       = sort(tolist(local.hostnames))
}

output "wildcard_hostname" {
  description = "내부 Ingress Controller(Traefik)로 전달하는 와일드카드 호스트 패턴입니다."
  value       = local.wildcard_hostname
}
