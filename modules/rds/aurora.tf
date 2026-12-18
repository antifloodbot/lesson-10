# Aurora-кластер: створюється, коли use_aurora = true.
# Кластер зберігає дані, а інстанси (writer і reader-и) обробляють запити.

locals {
  # multi_az для Aurora означає щонайменше один reader в іншій AZ
  aurora_reader_count = var.use_aurora ? max(var.aurora_replica_count, var.multi_az ? 1 : 0) : 0
}

# ---------- Cluster Parameter Group ----------
resource "aws_rds_cluster_parameter_group" "this" {
  count = var.use_aurora ? 1 : 0

  name_prefix = "${var.name}-cluster-"
  family      = local.family
  description = "${local.engine} cluster parameters for ${var.name}"

  dynamic "parameter" {
    for_each = var.cluster_parameters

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

# ---------- Кластер ----------
resource "aws_rds_cluster" "this" {
  count = var.use_aurora ? 1 : 0

  cluster_identifier = var.name
  engine             = local.engine
  engine_version     = local.engine_version
  engine_mode        = "provisioned"

  database_name   = var.db_name
  master_username = var.username
  master_password = local.master_password
  port            = local.port

  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = [aws_security_group.this.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.this[0].name
  storage_encrypted               = true

  backup_retention_period   = max(var.backup_retention_period, 1) # Aurora вимагає щонайменше 1 день
  copy_tags_to_snapshot     = true
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final"
  deletion_protection       = var.deletion_protection
  apply_immediately         = var.apply_immediately

  tags = local.tags
}

# ---------- Writer ----------
resource "aws_rds_cluster_instance" "writer" {
  count = var.use_aurora ? 1 : 0

  identifier         = "${var.name}-writer"
  cluster_identifier = aws_rds_cluster.this[0].id
  engine             = aws_rds_cluster.this[0].engine
  engine_version     = aws_rds_cluster.this[0].engine_version
  instance_class     = local.instance_class

  db_subnet_group_name    = aws_db_subnet_group.this.name
  db_parameter_group_name = aws_db_parameter_group.this.name
  publicly_accessible     = var.publicly_accessible

  # Найвищий пріоритет: саме цей інстанс лишається writer
  promotion_tier             = 0
  apply_immediately          = var.apply_immediately
  auto_minor_version_upgrade = var.auto_minor_version_upgrade

  tags = merge(local.tags, { Name = "${var.name}-writer", Role = "writer" })
}

# ---------- Reader-и ----------
resource "aws_rds_cluster_instance" "reader" {
  count = local.aurora_reader_count

  identifier         = "${var.name}-reader-${count.index + 1}"
  cluster_identifier = aws_rds_cluster.this[0].id
  engine             = aws_rds_cluster.this[0].engine
  engine_version     = aws_rds_cluster.this[0].engine_version
  instance_class     = local.instance_class

  db_subnet_group_name    = aws_db_subnet_group.this.name
  db_parameter_group_name = aws_db_parameter_group.this.name
  publicly_accessible     = var.publicly_accessible

  promotion_tier             = 1
  apply_immediately          = var.apply_immediately
  auto_minor_version_upgrade = var.auto_minor_version_upgrade

  tags = merge(local.tags, { Name = "${var.name}-reader-${count.index + 1}", Role = "reader" })

  # Перший створений інстанс кластера стає writer, тому reader-и — після нього
  depends_on = [aws_rds_cluster_instance.writer]
}
