# Спільні ресурси для обох режимів (RDS і Aurora):
# DB Subnet Group, Security Group, пароль і DB Parameter Group.

locals {
  is_postgres = var.engine == "postgres"

  # Реальна назва рушія в AWS
  engine = var.use_aurora ? "aurora-${local.is_postgres ? "postgresql" : "mysql"}" : var.engine

  # Версії за замовчуванням (доступні в eu-north-1 на момент написання)
  default_engine_versions = {
    "postgres"          = "18.6"
    "mysql"             = "8.4.13"
    "aurora-postgresql" = "18.6"
    "aurora-mysql"      = "8.4.mysql_aurora.8.4.12"
  }
  engine_version = coalesce(var.engine_version, local.default_engine_versions[local.engine])

  # Aurora не має класу micro, найменший — medium
  instance_class = coalesce(var.instance_class, var.use_aurora ? "db.t4g.medium" : "db.t4g.micro")

  port = coalesce(var.port, local.is_postgres ? 5432 : 3306)

  # Family: postgres18, aurora-postgresql18, mysql8.4, aurora-mysql8.4
  # PostgreSQL рахує мажорну версію одним числом, MySQL — двома (8.0, 8.4)
  version_parts = split(".", local.engine_version)
  major_version = local.is_postgres ? local.version_parts[0] : "${local.version_parts[0]}.${local.version_parts[1]}"
  family        = coalesce(var.parameter_group_family, "${local.engine}${local.major_version}")

  # Базові параметри для кожного рушія
  default_parameters = {
    postgres = {
      max_connections = "100"  # статичний, потребує перезапуску
      log_statement   = "ddl"  # логувати зміни схеми (CREATE, ALTER, DROP)
      work_mem        = "4096" # кБ пам'яті на операцію сортування/хешування
    }
    # У MySQL немає log_statement і work_mem, тому найближчі аналоги
    mysql = {
      max_connections = "100"
      general_log     = "0" # повний лог запитів вимкнено (дуже об'ємний)
      slow_query_log  = "1" # логувати повільні запити
      long_query_time = "2" # повільний запит — довший за 2 секунди
    }
  }
  parameters = merge(local.default_parameters[var.engine], var.parameters)

  master_password = coalesce(var.password, random_password.master.result)

  tags = merge(var.tags, { Name = var.name })
}

# ---------- Пароль ----------
# RDS забороняє в паролі символи / @ " і пробіл, тому лише літери та цифри
resource "random_password" "master" {
  length  = 32
  special = false
}

# ---------- DB Subnet Group ----------
resource "aws_db_subnet_group" "this" {
  name        = "${var.name}-subnets"
  description = "Subnets for ${var.name}"
  subnet_ids  = var.subnet_ids
  tags        = local.tags
}

# ---------- Security Group ----------
resource "aws_security_group" "this" {
  name        = "${var.name}-sg"
  description = "Access to ${var.name} database port"
  vpc_id      = var.vpc_id
  tags        = merge(local.tags, { Name = "${var.name}-sg" })
}

# Вхідний трафік лише на порт бази і лише з дозволених мереж/SG.
# Вихідних правил немає: базі не потрібно ініціювати з'єднання.
resource "aws_vpc_security_group_ingress_rule" "cidr" {
  for_each = toset(var.allowed_cidr_blocks)

  security_group_id = aws_security_group.this.id
  description       = "DB access from ${each.value}"
  ip_protocol       = "tcp"
  from_port         = local.port
  to_port           = local.port
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_ingress_rule" "sg" {
  for_each = toset(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.this.id
  description                  = "DB access from ${each.value}"
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
  referenced_security_group_id = each.value
}

# ---------- DB Parameter Group ----------
# Для RDS підключається до інстансу, для Aurora — до кожного writer/reader.
# max_connections, log_statement і work_mem в Aurora є параметрами рівня інстансу.
# name_prefix + create_before_destroy: при зміні engine або use_aurora змінюється family,
# і нова група створюється до видалення старої.
resource "aws_db_parameter_group" "this" {
  name_prefix = "${var.name}-"
  family      = local.family
  description = "${local.engine} parameters for ${var.name}"

  dynamic "parameter" {
    for_each = local.parameters

    content {
      name         = parameter.key
      value        = parameter.value
      apply_method = contains(var.pending_reboot_parameters, parameter.key) ? "pending-reboot" : "immediate"
    }
  }

  tags = local.tags

  lifecycle {
    create_before_destroy = true
  }
}
