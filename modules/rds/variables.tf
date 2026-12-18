# ---------- Тип бази ----------
variable "name" {
  description = "Ім'я бази: ідентифікатор RDS-інстансу або Aurora-кластера і префікс для всіх ресурсів модуля"
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,49}$", var.name))
    error_message = "name: малі латинські літери, цифри та дефіс, починається з літери, до 50 символів."
  }
}

variable "use_aurora" {
  description = "true: Aurora-кластер (writer + опційні reader-и). false: одна RDS-інстанція (aws_db_instance)"
  type        = bool
  default     = false
}

variable "engine" {
  description = "Рушій бази: postgres або mysql. З use_aurora = true модуль сам використовує aurora-postgresql або aurora-mysql"
  type        = string
  default     = "postgres"

  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "engine має бути postgres або mysql."
  }
}

variable "engine_version" {
  description = "Версія рушія. null: версія за замовчуванням модуля для обраної пари engine/use_aurora (див. README)"
  type        = string
  default     = null
}

variable "instance_class" {
  description = "Клас інстансу. null: db.t4g.micro для RDS і db.t4g.medium для Aurora (найменший клас, який підтримує Aurora)"
  type        = string
  default     = null
}

variable "multi_az" {
  description = "Відмовостійкість у кількох AZ. RDS: standby-копія (multi_az). Aurora: щонайменше один reader в іншій AZ"
  type        = bool
  default     = false
}

variable "aurora_replica_count" {
  description = "Кількість reader-інстансів Aurora (на додачу до writer). Ігнорується, якщо use_aurora = false"
  type        = number
  default     = 0

  validation {
    condition     = var.aurora_replica_count >= 0 && var.aurora_replica_count <= 15
    error_message = "aurora_replica_count: від 0 до 15."
  }
}

# ---------- Креденшели ----------
variable "db_name" {
  description = "Ім'я бази даних, яка створюється разом із сервером"
  type        = string
  default     = "appdb"

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,62}$", var.db_name))
    error_message = "db_name: латинські літери, цифри та _, починається з літери."
  }
}

variable "username" {
  description = "Ім'я головного користувача (master user)"
  type        = string
  default     = "dbadmin"

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,15}$", var.username))
    error_message = "username: латинські літери, цифри та _, починається з літери, до 16 символів (обмеження MySQL)."
  }
}

variable "password" {
  description = "Пароль головного користувача. null: модуль генерує випадковий пароль (див. output password)"
  type        = string
  default     = null
  sensitive   = true
}

# ---------- Мережа ----------
variable "vpc_id" {
  description = "ID VPC, у якій створюється Security Group бази"
  type        = string
}

variable "subnet_ids" {
  description = "Підмережі для DB Subnet Group (зазвичай приватні). Потрібні щонайменше дві різні AZ"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "subnet_ids: потрібно щонайменше дві підмережі в різних AZ."
  }
}

variable "port" {
  description = "Порт бази. null: 5432 для postgres, 3306 для mysql"
  type        = number
  default     = null
}

variable "allowed_cidr_blocks" {
  description = "CIDR-блоки, з яких дозволено підключення до порту бази (наприклад, CIDR VPC)"
  type        = list(string)
  default     = []
}

variable "allowed_security_group_ids" {
  description = "Security Group, з яких дозволено підключення до порту бази (наприклад, SG нод EKS)"
  type        = list(string)
  default     = []
}

variable "publicly_accessible" {
  description = "Чи отримує база публічну IP-адресу. Для продакшну лишайте false"
  type        = bool
  default     = false
}

# ---------- Сховище (лише RDS) ----------
variable "allocated_storage" {
  description = "Розмір диска RDS-інстансу в ГБ. Aurora масштабує сховище сама"
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Межа автозбільшення диска RDS у ГБ. 0: автозбільшення вимкнено"
  type        = number
  default     = 0
}

variable "storage_type" {
  description = "Тип диска RDS-інстансу: gp3, gp2, io1, io2"
  type        = string
  default     = "gp3"
}

# ---------- Параметри рушія ----------
variable "parameter_group_family" {
  description = "Family для parameter group (наприклад, postgres18). null: обчислюється з engine і engine_version"
  type        = string
  default     = null
}

variable "parameters" {
  description = <<-EOT
    Параметри рушія для DB Parameter Group (RDS-інстанс або інстанси Aurora).
    Додаються до базових: postgres — max_connections, log_statement, work_mem;
    mysql — max_connections, general_log, slow_query_log, long_query_time.
    Значення з однаковим ключем перевизначають базові.
  EOT
  type        = map(string)
  default     = {}
}

variable "cluster_parameters" {
  description = "Параметри рівня кластера для Aurora Cluster Parameter Group (наприклад, timezone). Ігнорується без Aurora"
  type        = map(string)
  default     = {}
}

variable "pending_reboot_parameters" {
  description = "Статичні параметри: застосовуються з apply_method = pending-reboot (після перезапуску). Решта — immediate"
  type        = list(string)
  default     = ["max_connections", "shared_buffers", "shared_preload_libraries", "max_worker_processes", "max_locks_per_transaction"]
}

# ---------- Резервні копії та обслуговування ----------
variable "backup_retention_period" {
  description = "Скільки днів зберігати автоматичні бекапи (1–35; для RDS 0 вимикає бекапи)"
  type        = number
  default     = 1
}

variable "skip_final_snapshot" {
  description = "Не робити фінальний снапшот під час видалення. Для навчального середовища true, для продакшну false"
  type        = bool
  default     = true
}

variable "deletion_protection" {
  description = "Захист від видалення. Якщо true, terraform destroy не видалить базу"
  type        = bool
  default     = false
}

variable "apply_immediately" {
  description = "Застосовувати зміни одразу, а не у вікні обслуговування"
  type        = bool
  default     = false
}

variable "auto_minor_version_upgrade" {
  description = "Автоматично оновлювати мінорну версію рушія у вікні обслуговування"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Додаткові теги для всіх ресурсів модуля"
  type        = map(string)
  default     = {}
}
