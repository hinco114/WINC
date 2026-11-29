output "name" {
  description = "Name of the EKS cluster."
  value       = module.eks.cluster_name
}

output "endpoint" {
  description = "Kubernetes API endpoint for the EKS cluster."
  value       = module.eks.cluster_endpoint
}

output "certificate_authority_data" {
  description = "Base64-encoded certificate authority for the EKS API endpoint."
  value       = module.eks.cluster_certificate_authority_data
}
