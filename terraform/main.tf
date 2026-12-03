resource "aws_eip" "nat_instance_eip" {
  domain = "vpc"

  tags = {
    Name = "${var.tag_prefix}-nat-eip"
  }
}

resource "aws_eip" "bastion_eip" {
  domain = "vpc"

  tags = {
    Name = "${var.tag_prefix}-bastion-eip"
  }
}

module "vpc" {
  source = "../terraform-modules/vpc"

  tag_prefix         = var.tag_prefix
  use_nat_instance   = true
  nat_instance_arch  = "arm64"
  nat_instance_type  = "t4g.micro"
  eip_allocation_ids = [aws_eip.nat_instance_eip.id]
}

resource "aws_key_pair" "default_key_pair" {
  key_name   = "${var.tag_prefix}-default-key-pair"
  public_key = data.local_file.id_rsa_pub.content
}

module "bastion" {
  source = "../terraform-modules/bastion"

  tag_prefix                       = var.tag_prefix
  vpc_id                           = module.vpc.vpc_id
  vpc_cidr_block                   = module.vpc.vpc_cidr_block
  public_subnet_id                 = module.vpc.public_subnets[0]
  bastion_ami                      = data.aws_ami.amazon_linux_2023.id
  bastion_instance_type            = "t3.micro"
  enable_eice_ingress              = true
  eice_sg_id                       = module.vpc.eice_sg_id
  key_pair_name                    = aws_key_pair.default_key_pair.key_name
  create_eip                       = false
  eip_allocation_id                = aws_eip.bastion_eip.id
  tailscale_authkey_parameter_name = var.tailscale_authkey_parameter_name
  tailscale_advertise_routes       = [module.vpc.vpc_cidr_block]
  tailscale_accept_routes          = false
}

// Bastion 에 현재 공인 IP 주소 허용 처리
resource "aws_security_group_rule" "bastion_sg_rule" {
  security_group_id = module.bastion.bastion_sg_id

  type        = "ingress"
  from_port   = 0
  to_port     = 0
  protocol    = "-1"
  cidr_blocks = [local.my_ip_cidr]
}

module "eks-cluster" {
  source = "../terraform-modules/eks"

  tag_prefix         = var.tag_prefix
  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnets
  kubernetes_version = "1.37"

  bastion_ingress = {
    security_group_id = module.bastion.bastion_sg_id
  }
  endpoint_public_access_cidrs = [local.my_ip_cidr]
}

module "shared_alb" {
  count  = local.shared_alb_enabled ? 1 : 0
  source = "../terraform-modules/eks-plugins/shared-alb"

  providers = {
    kubernetes = kubernetes.eks
  }

  group_name      = "${lower(var.tag_prefix)}-shared"
  certificate_arn = data.aws_acm_certificate.alb[0].arn
  subnet_ids      = module.vpc.public_subnets
}

module "argocd" {
  count  = var.enable_argocd ? 1 : 0
  source = "../terraform-modules/eks-plugins/argocd"

  providers = {
    helm       = helm.eks
    kubernetes = kubernetes.eks
  }

  values_path = "${path.module}/configs/argocd-values.yaml"
  public_ingress = var.argocd_public_ingress ? {
    hostname           = local.argocd_hostname
    ingress_class_name = module.shared_alb[0].ingress_class_name
  } : null
  tunnel_ingress = local.argocd_via_traefik ? {
    hostname = local.argocd_hostname
  } : null
  external_hostname = local.argocd_via_direct_tunnel ? local.argocd_hostname : null

  oidc               = var.argocd_oidc
  oidc_client_secret = var.argocd_oidc_client_secret

  bootstrap_root_app = var.enable_argocd_infra_bootstrap ? {
    repo_url        = var.argocd_infra_repo_url
    target_revision = var.argocd_infra_target_revision
    path            = "k8s/infra/apps"
  } : null
}

locals {
  argocd_hostname          = coalesce(var.argocd_hostname, "argocd.${var.domain_name}")
  shared_alb_enabled       = var.enable_shared_alb_ingress_class || (var.enable_argocd && var.argocd_public_ingress)
  argocd_via_traefik       = !var.argocd_public_ingress && var.enable_cloudflare_tunnel && var.cloudflare_tunnel_expose_argocd && var.cloudflare_tunnel_wildcard_ingress
  argocd_via_direct_tunnel = !var.argocd_public_ingress && var.enable_cloudflare_tunnel && var.cloudflare_tunnel_expose_argocd && !var.cloudflare_tunnel_wildcard_ingress

  ghcr_pull_secret_enabled = (
    try(trimspace(var.ghcr_github_app_id), "") != "" &&
    try(trimspace(var.ghcr_github_app_install_id), "") != "" &&
    try(trimspace(var.ghcr_github_app_private_key_path), "") != ""
  )

  cloudflare_tunnel_ingress_rules = concat(
    local.argocd_via_direct_tunnel ? [{
      hostname      = local.argocd_hostname
      service       = "https://argocd-server.argocd.svc.cluster.local:443"
      no_tls_verify = true
    }] : [],
    var.cloudflare_tunnel_ingress_rules,
  )
}

module "external_secrets" {
  count  = var.enable_external_secrets ? 1 : 0
  source = "../terraform-modules/eks-plugins/external-secrets"

  providers = {
    kubernetes = kubernetes.eks
  }

  ghcr_pull_secret = local.ghcr_pull_secret_enabled ? {
    app_id       = var.ghcr_github_app_id
    install_id   = var.ghcr_github_app_install_id
    key_revision = var.ghcr_github_app_key_revision
  } : null

  ghcr_github_app_private_key = var.enable_external_secrets && local.ghcr_pull_secret_enabled ? file(pathexpand(trimspace(var.ghcr_github_app_private_key_path))) : null
}

module "external_dns" {
  count  = var.enable_external_dns ? 1 : 0
  source = "../terraform-modules/eks-plugins/external-dns"

  providers = {
    kubernetes = kubernetes.eks
  }

  domain_name          = var.domain_name
  cloudflare_api_token = var.cloudflare_api_token
  secret_revision      = var.external_dns_secret_revision
}

module "cloudflare_tunnel" {
  count  = var.enable_cloudflare_tunnel ? 1 : 0
  source = "../terraform-modules/eks-plugins/cloudflare-tunnel"

  providers = {
    cloudflare = cloudflare
    kubernetes = kubernetes.eks
  }

  cloudflare_zone_id                = var.cloudflare_zone_id
  tunnel_name                       = "${var.tag_prefix}-eks"
  ingress_rules                     = local.cloudflare_tunnel_ingress_rules
  wildcard_domain                   = var.cloudflare_tunnel_wildcard_ingress ? var.domain_name : null
  create_traefik_endpoint_configmap = var.cloudflare_tunnel_wildcard_ingress
}

module "acm" {
  source = "../terraform-modules/acm"

  providers = {
    cloudflare = cloudflare
  }

  domain_name               = var.domain_name
  subject_alternative_names = var.subject_alternative_names
  cloudflare_zone_id        = var.cloudflare_zone_id
}
