variable "tag_prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "vpc_cidr_block" {
  type = string
}

variable "public_subnet_id" {
  type = string
}

variable "bastion_ami" {
  type = string
}

variable "bastion_instance_type" {
  type = string
}

variable "eice_sg_id" {
  type    = string
  default = ""
}

variable "enable_eice_ingress" {
  type        = bool
  default     = false
  description = "Enable ingress rule from EC2 Instance Connect Endpoint"
}

variable "key_pair_name" {
  type = string
}

variable "eip_allocation_id" {
  type        = string
  default     = null
  nullable    = true
  description = "Existing EIP allocation ID to attach when create_eip is false"
}

variable "create_eip" {
  type        = bool
  default     = true
  description = "Whether the module should create and attach a new EIP"
}

variable "tailscale_authkey_parameter_name" {
  type        = string
  nullable    = false
  description = "Name of the SSM SecureString encrypted with the AWS managed key that stores the Tailscale auth key"
}

variable "tailscale_hostname" {
  type        = string
  nullable    = true
  default     = null
  description = "Hostname to register in Tailscale. Defaults to <tag_prefix>-bastion"
}

variable "tailscale_advertise_tags" {
  type        = list(string)
  description = "Tailscale tags to advertise"
  default     = ["tag:bastion"]
}

variable "tailscale_advertise_routes" {
  type        = list(string)
  description = "Subnet routes to advertise to Tailscale"
  default     = []
}

variable "tailscale_accept_routes" {
  type        = bool
  description = "Accept routes advertised by other Tailscale nodes"
  default     = false
}
