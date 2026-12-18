output "namespace" {
  description = "Namespace Jenkins"
  value       = kubernetes_namespace.jenkins.metadata[0].name
}

output "url" {
  description = "Адреса Jenkins після запуску port_forward_command"
  value       = "http://localhost:8080"
}

output "port_forward_command" {
  description = "Команда для доступу до Jenkins"
  value       = "kubectl -n ${helm_release.jenkins.namespace} port-forward svc/${helm_release.jenkins.name} 8080:8080"
}

output "admin_username" {
  description = "Логін адміністратора"
  value       = local.admin_username
}

output "admin_password" {
  description = "Пароль адміністратора"
  value       = random_password.admin.result
  sensitive   = true
}
