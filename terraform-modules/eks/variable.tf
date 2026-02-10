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