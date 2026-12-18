output "namespace" {
  description = "Namespace Argo CD"
  value       = kubernetes_namespace.argocd.metadata[0].name
}

output "hostname" {
  description = "Внутрішнє DNS-ім'я сервера Argo CD у кластері"
  value       = "argocd-server.${helm_release.argocd.namespace}.svc.cluster.local"
}

output "url" {
  description = "Адреса Argo CD після запуску port_forward_command"
  value       = "http://localhost:8081"
}

output "port_forward_command" {
  description = "Команда для доступу до Argo CD"
  value       = "kubectl -n ${helm_release.argocd.namespace} port-forward svc/argocd-server 8081:80"
}

output "admin_password" {
  description = "Початковий пароль користувача admin"
  value       = random_password.admin.result
  sensitive   = true
}
