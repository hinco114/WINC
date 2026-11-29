module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = "${var.tag_prefix}-eks"
  kubernetes_version = var.kubernetes_version

  # Optional
  endpoint_public_access       = length(var.endpoint_public_access_cidrs) > 0
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs

  # Optional: Adds the current caller identity as an administrator via cluster access entry
  enable_cluster_creator_admin_permissions = true

  compute_config = {
    enabled    = true # This will enable 'EKS Auto mode'
    node_pools = ["general-purpose"]
  }

  vpc_id     = var.vpc_id
  subnet_ids = var.subnet_ids

  tags = {
    Name = "${var.tag_prefix}-eks"
  }
}

resource "aws_security_group_rule" "ingress_from_bastion" {
  count = var.bastion_security_group_id != null ? 1 : 0

  description              = "Ingress from Bastion"
  protocol                 = "tcp"
  from_port                = 443
  to_port                  = 443
  type                     = "ingress"
  source_security_group_id = var.bastion_security_group_id
  security_group_id        = module.eks.cluster_security_group_id
}
