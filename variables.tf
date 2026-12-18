variable "node_instance_types" {
  description = "Типи EC2-інстансів для нод. m7i-flex.large (8 ГБ) доступний і на безкоштовному плані AWS"
  type        = list(string)
  default     = ["m7i-flex.large"]
}

# ---------- Git-репозиторії ----------
variable "app_repo_url" {
  description = "Репозиторій з кодом Django і Dockerfile"
  type        = string
  default     = "https://github.com/antifloodbot/lesson-4.git"
}

variable "app_repo_branch" {
  description = "Гілка репозиторію із застосунком"
  type        = string
  default     = "lesson-4"
}

variable "gitops_repo_url" {
  description = "Цей репозиторій: Jenkinsfile і Helm-чарт, за яким стежить Argo CD"
  type        = string
  default     = "https://github.com/antifloodbot/lesson-10.git"
}

variable "gitops_branch" {
  description = "Гілка, в яку Jenkins пушить новий тег і за якою стежить Argo CD"
  type        = string
  default     = "main"
}

# ---------- Доступ Jenkins до GitHub ----------
variable "github_username" {
  description = "Користувач GitHub, від імені якого Jenkins пушить зміни"
  type        = string
  default     = "antifloodbot"
}

variable "github_token" {
  description = "Fine-grained токен GitHub з правом Contents: Read and write лише на gitops_repo_url"
  type        = string
  sensitive   = true
}

# ---------- База даних (modules/rds) ----------
variable "rds_use_aurora" {
  description = "true: Aurora-кластер, false: одна RDS-інстанція"
  type        = bool
  default     = false
}

variable "rds_engine" {
  description = "Рушій бази: postgres або mysql"
  type        = string
  default     = "postgres"
}

variable "rds_engine_version" {
  description = "Версія рушія. null: версія за замовчуванням модуля rds"
  type        = string
  default     = null
}

variable "rds_instance_class" {
  description = "Клас інстансу. null: db.t4g.micro для RDS, db.t4g.medium для Aurora"
  type        = string
  default     = null
}

variable "rds_multi_az" {
  description = "Відмовостійкість у кількох AZ (RDS: standby, Aurora: reader в іншій AZ)"
  type        = bool
  default     = false
}

variable "rds_parameters" {
  description = "Параметри рушія поверх базових (max_connections, log_statement, work_mem тощо)"
  type        = map(string)
  default     = {}
}
