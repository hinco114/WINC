variable "ingress_class_name" {
  description = "EKS Auto Mode 공용 ALB용 IngressClass 및 IngressClassParams 이름입니다."
  type        = string
  default     = "eks-auto-alb"
  nullable    = false
}

variable "group_name" {
  description = "여러 Ingress가 단일 AWS ALB를 공유할 때 사용하는 IngressClassParams group 이름입니다."
  type        = string
  nullable    = false
}

variable "certificate_arn" {
  description = "ALB HTTPS 리스너에 연결할 발급 완료된 ACM 인증서 ARN입니다."
  type        = string
  nullable    = false
}

variable "subnet_ids" {
  description = "ALB가 배치될 VPC 퍼블릭 서브넷 ID 목록입니다."
  type        = list(string)
  nullable    = false
}
