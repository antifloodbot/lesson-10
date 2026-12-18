# Однакові outputs для обох режимів: код, що використовує модуль, не залежить від use_aurora

output "is_aurora" {
  description = "true, якщо створено Aurora-кластер"
  value       = var.use_aurora
}

output "engine" {
  description = "Рушій бази в AWS (postgres, mysql, aurora-postgresql, aurora-mysql)"
  value       = local.engine
}

output "engine_version" {
  description = "Фактична версія рушія"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].engine_version_actual) : one(aws_db_instance.this[*].engine_version_actual)
}

output "instance_class" {
  description = "Клас інстансу (для Aurora — клас writer і reader-ів)"
  value       = local.instance_class
}

output "identifier" {
  description = "Ідентифікатор RDS-інстансу або Aurora-кластера"
  value       = var.name
}

output "arn" {
  description = "ARN RDS-інстансу або Aurora-кластера"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].arn) : one(aws_db_instance.this[*].arn)
}

output "endpoint" {
  description = "Хост для запису (Aurora: cluster endpoint, RDS: адреса інстансу), без порту"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].endpoint) : one(aws_db_instance.this[*].address)
}

output "reader_endpoint" {
  description = "Хост для читання (Aurora: reader endpoint, RDS: та сама адреса, що й endpoint)"
  value       = var.use_aurora ? one(aws_rds_cluster.this[*].reader_endpoint) : one(aws_db_instance.this[*].address)
}

output "port" {
  description = "Порт бази"
  value       = local.port
}

output "db_name" {
  description = "Ім'я бази даних"
  value       = var.db_name
}

output "username" {
  description = "Ім'я головного користувача"
  value       = var.username
}

output "password" {
  description = "Пароль головного користувача"
  value       = local.master_password
  sensitive   = true
}

output "security_group_id" {
  description = "ID Security Group бази"
  value       = aws_security_group.this.id
}

output "subnet_group_name" {
  description = "Ім'я DB Subnet Group"
  value       = aws_db_subnet_group.this.name
}

output "parameter_group_name" {
  description = "Ім'я DB Parameter Group (RDS-інстанс або інстанси Aurora)"
  value       = aws_db_parameter_group.this.name
}

output "cluster_parameter_group_name" {
  description = "Ім'я Aurora Cluster Parameter Group (null для RDS)"
  value       = one(aws_rds_cluster_parameter_group.this[*].name)
}

output "aurora_instance_ids" {
  description = "Ідентифікатори інстансів Aurora: writer першим, далі reader-и (порожній список для RDS)"
  value       = concat(aws_rds_cluster_instance.writer[*].identifier, aws_rds_cluster_instance.reader[*].identifier)
}
