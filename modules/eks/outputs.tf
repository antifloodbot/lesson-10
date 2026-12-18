output "cluster_name" {
  description = "Ім'я EKS-кластера"
  value       = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "Адреса Kubernetes API"
  value       = aws_eks_cluster.main.endpoint
}

output "cluster_version" {
  description = "Версія Kubernetes"
  value       = aws_eks_cluster.main.version
}

output "cluster_certificate_authority_data" {
  description = "CA-сертифікат кластера (base64)"
  value       = aws_eks_cluster.main.certificate_authority[0].data
}

output "node_group_name" {
  description = "Ім'я групи нод"
  value       = aws_eks_node_group.main.node_group_name
}

output "oidc_provider_arn" {
  description = "ARN OIDC-провайдера кластера (для IAM-ролей подів)"
  value       = aws_iam_openid_connect_provider.main.arn
}

output "oidc_issuer" {
  description = "Адреса OIDC-провайдера без https://"
  value       = local.oidc_issuer
}
