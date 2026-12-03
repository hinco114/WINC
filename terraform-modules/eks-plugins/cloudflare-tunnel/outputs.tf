output "tunnel_id" {
  description = "생성된 Cloudflare Tunnel ID입니다."
  value       = cloudflare_zero_trust_tunnel_cloudflared.this.id
}

output "tunnel_cname" {
  description = "Cloudflare Tunnel CNAME 대상 호스트명입니다."
  value       = "${cloudflare_zero_trust_tunnel_cloudflared.this.id}.cfargotunnel.com"
}

output "hostnames" {
  description = "Cloudflare Tunnel DNS 레코드가 생성된 호스트명 목록입니다."
  value       = sort(tolist(local.hostnames))
}
