resource "aws_security_group" "bastion_sg" {
  name   = "${var.tag_prefix}-bastion-sg"
  vpc_id = var.vpc_id

  # lifecycle을 사용하여 외부에서 관리되는 규칙을 무시
  lifecycle {
    ignore_changes = [ingress, egress]
  }

  tags = {
    Name = "${var.tag_prefix}-bastion-sg"
  }
}

# VPC 내부 트래픽 허용 규칙
resource "aws_security_group_rule" "bastion_vpc_ingress" {
  security_group_id = aws_security_group.bastion_sg.id
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = [var.vpc_cidr_block]
  description       = "Allow all traffic from VPC"
}

# EICE에서의 트래픽 허용 규칙
resource "aws_security_group_rule" "bastion_eice_ingress" {
  count = var.enable_eice_ingress ? 1 : 0

  security_group_id        = aws_security_group.bastion_sg.id
  type                     = "ingress"
  from_port                = 0
  to_port                  = 0
  protocol                 = "-1"
  source_security_group_id = var.eice_sg_id
  description              = "Allow all traffic from EC2 Instance Connect Endpoint"
}

# 모든 아웃바운드 트래픽 허용
resource "aws_security_group_rule" "bastion_egress" {
  security_group_id = aws_security_group.bastion_sg.id
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  description       = "Allow all outbound traffic"
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_partition" "current" {}

locals {
  tailscale_hostname         = coalesce(var.tailscale_hostname, "${var.tag_prefix}-bastion")
  tailscale_advertise_tags   = join(",", var.tailscale_advertise_tags)
  tailscale_advertise_routes = join(",", var.tailscale_advertise_routes)
  tailscale_authkey_arn      = "arn:${data.aws_partition.current.partition}:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/${trimprefix(var.tailscale_authkey_parameter_name, "/")}"
}

resource "aws_iam_role" "bastion_role" {
  name = "${var.tag_prefix}-bastion-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.bastion_role.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "tailscale_authkey_read" {
  name = "${var.tag_prefix}-bastion-tailscale-authkey-read"
  role = aws_iam_role.bastion_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ssm:GetParameter"
        ]
        Resource = local.tailscale_authkey_arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "bastion_profile" {
  name = "${var.tag_prefix}-bastion-profile"
  role = aws_iam_role.bastion_role.name
}

resource "aws_eip" "bastion_eip" {
  count  = var.create_eip ? 1 : 0
  domain = "vpc"

  tags = {
    Name = "${var.tag_prefix}-bastion-eip"
  }
}

resource "aws_eip_association" "bastion_eip_association" {
  instance_id   = aws_instance.bastion.id
  allocation_id = var.create_eip ? aws_eip.bastion_eip[0].id : var.eip_allocation_id

  lifecycle {
    precondition {
      condition     = var.create_eip || var.eip_allocation_id != null
      error_message = "eip_allocation_id must be provided when create_eip is false."
    }
  }
}

resource "aws_instance" "bastion" {
  lifecycle {
    ignore_changes = [
      ami,
    ]
  }
  ami                         = var.bastion_ami
  instance_type               = var.bastion_instance_type
  subnet_id                   = var.public_subnet_id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.bastion_sg.id]
  key_name                    = var.key_pair_name
  iam_instance_profile        = aws_iam_instance_profile.bastion_profile.name
  user_data_replace_on_change = true
  user_data                   = <<-EOF
    #!/bin/bash
    set -euo pipefail

    exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

    dnf install -y jq awscli

    curl -fsSL https://tailscale.com/install.sh | sh
    systemctl enable --now tailscaled

    cat > /etc/sysctl.d/99-tailscale-router.conf <<SYSCTL
    net.ipv4.ip_forward = 1
    SYSCTL
    sysctl --system

    TOKEN=$(curl -sS -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
    REGION=$(curl -sS -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/dynamic/instance-identity/document | jq -r '.region')

    AUTH_KEY=$(aws ssm get-parameter \
      --name "${var.tailscale_authkey_parameter_name}" \
      --with-decryption \
      --region "$REGION" \
      --query 'Parameter.Value' \
      --output text)

    TS_ARGS=(
      --authkey "$AUTH_KEY"
      --hostname "${local.tailscale_hostname}"
      --advertise-tags "${local.tailscale_advertise_tags}"
      --accept-routes=${var.tailscale_accept_routes}
      --ssh
    )

    if [ -n "${local.tailscale_advertise_routes}" ]; then
      TS_ARGS+=(--advertise-routes "${local.tailscale_advertise_routes}")
    fi

    tailscale up "$${TS_ARGS[@]}"
    tailscale set --snat-subnet-routes=true
    tailscale status
  EOF
  tags = {
    Name = "${var.tag_prefix}-bastion"
  }

  depends_on = [aws_iam_role_policy.tailscale_authkey_read]
}
