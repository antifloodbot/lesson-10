# ---------- S3 backend ----------
output "s3_bucket_name" {
  description = "Ім'я S3-бакета для стейтів"
  value       = module.s3_backend.s3_bucket_name
}

output "s3_bucket_url" {
  description = "URL S3-бакета для стейтів"
  value       = module.s3_backend.s3_bucket_url
}

output "dynamodb_table_name" {
  description = "Ім'я DynamoDB-таблиці для блокування стейтів"
  value       = module.s3_backend.dynamodb_table_name
}

# ---------- VPC ----------
output "vpc_id" {
  description = "ID VPC"
  value       = module.vpc.vpc_id
}

output "public_subnet_ids" {
  description = "ID публічних підмереж"
  value       = module.vpc.public_subnet_ids
}

output "private_subnet_ids" {
  description = "ID приватних підмереж"
  value       = module.vpc.private_subnet_ids
}

output "internet_gateway_id" {
  description = "ID Internet Gateway"
  value       = module.vpc.internet_gateway_id
}

output "nat_gateway_id" {
  description = "ID NAT Gateway"
  value       = module.vpc.nat_gateway_id
}

# ---------- ECR ----------
output "ecr_repository_url" {
  description = "URL ECR-репозиторію"
  value       = module.ecr.repository_url
}

output "ecr_repository_name" {
  description = "Ім'я ECR-репозиторію"
  value       = module.ecr.repository_name
}

# ---------- EKS ----------
output "eks_cluster_name" {
  description = "Ім'я EKS-кластера"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "Адреса Kubernetes API"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_version" {
  description = "Версія Kubernetes"
  value       = module.eks.cluster_version
}

output "kubeconfig_command" {
  description = "Команда для налаштування kubectl"
  value       = "aws eks update-kubeconfig --region ${local.region} --name ${module.eks.cluster_name}"
}

# ---------- Jenkins ----------
output "jenkins_url" {
  description = "Адреса Jenkins після запуску jenkins_port_forward"
  value       = module.jenkins.url
}

output "jenkins_port_forward" {
  description = "Команда для доступу до Jenkins"
  value       = module.jenkins.port_forward_command
}

output "jenkins_admin_username" {
  description = "Логін адміністратора Jenkins"
  value       = module.jenkins.admin_username
}

output "jenkins_admin_password" {
  description = "Пароль адміністратора Jenkins"
  value       = module.jenkins.admin_password
  sensitive   = true
}

# ---------- Argo CD ----------
output "argocd_hostname" {
  description = "Внутрішнє DNS-ім'я сервера Argo CD у кластері"
  value       = module.argo_cd.hostname
}

output "argocd_url" {
  description = "Адреса Argo CD після запуску argocd_port_forward"
  value       = module.argo_cd.url
}

output "argocd_port_forward" {
  description = "Команда для доступу до Argo CD"
  value       = module.argo_cd.port_forward_command
}

output "argocd_admin_password" {
  description = "Початковий пароль користувача admin в Argo CD"
  value       = module.argo_cd.admin_password
  sensitive   = true
}

# ---------- База даних ----------
output "db_is_aurora" {
  description = "true, якщо створено Aurora-кластер"
  value       = module.rds.is_aurora
}

output "db_engine" {
  description = "Рушій і версія бази"
  value       = "${module.rds.engine} ${module.rds.engine_version}"
}

output "db_endpoint" {
  description = "Хост бази для запису"
  value       = module.rds.endpoint
}

output "db_reader_endpoint" {
  description = "Хост бази для читання"
  value       = module.rds.reader_endpoint
}

output "db_port" {
  description = "Порт бази"
  value       = module.rds.port
}

output "db_name" {
  description = "Ім'я бази даних"
  value       = module.rds.db_name
}

output "db_username" {
  description = "Ім'я головного користувача"
  value       = module.rds.username
}

output "db_password" {
  description = "Пароль головного користувача"
  value       = module.rds.password
  sensitive   = true
}

output "db_security_group_id" {
  description = "ID Security Group бази"
  value       = module.rds.security_group_id
}

output "db_parameter_group_name" {
  description = "Ім'я DB Parameter Group"
  value       = module.rds.parameter_group_name
}
