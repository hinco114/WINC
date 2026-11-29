variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
}

variable "tag_prefix" {
  type = string
}

variable "kubernetes_version" {
  type = string
}

variable "bastion_security_group_id" {
  type    = string
  default = null
}

variable "endpoint_public_access_cidrs" {
  type        = list(string)
  default     = []
  description = "CIDRs allowed to access the public EKS endpoint. An empty list disables public access."
}
