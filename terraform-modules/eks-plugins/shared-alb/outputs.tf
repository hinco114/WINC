output "ingress_class_name" {
  description = "생성된 공용 ALB IngressClass 이름입니다."
  value       = kubernetes_ingress_class_v1.eks_auto_alb.metadata[0].name
}

output "group_name" {
  description = "공용 ALB 그룹 이름입니다."
  value       = var.group_name
}
